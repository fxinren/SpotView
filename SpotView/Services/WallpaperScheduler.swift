import Foundation
import AppKit
import CoreData

@MainActor
class WallpaperScheduler: ObservableObject {
    static var shared: WallpaperScheduler!

    private var timers: [String: Timer] = [:]
    private var sequentialCursors: [String: Int] = [:]
    @Published private(set) var nextFireDates: [String: Date] = [:]

    private let collectionRepo: CollectionRepository
    private let wallpaperImageRepo: WallpaperImageRepository
    private let displaySettingRepo: DisplaySettingRepository

    init(collectionRepo: CollectionRepository, wallpaperImageRepo: WallpaperImageRepository, displaySettingRepo: DisplaySettingRepository) {
        self.collectionRepo = collectionRepo
        self.wallpaperImageRepo = wallpaperImageRepo
        self.displaySettingRepo = displaySettingRepo
    }

    func start() {
        stop()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        for screen in NSScreen.screens {
            startTimer(for: screen)
        }
    }

    func stop() {
        NotificationCenter.default.removeObserver(self)
        for timer in timers.values {
            timer.invalidate()
        }
        timers.removeAll()
        nextFireDates.removeAll()
    }

    func nextFireDate(for screen: NSScreen) -> Date? {
        nextFireDates[screenID(for: screen)]
    }

    func isScheduling(for screen: NSScreen) -> Bool {
        timers[screenID(for: screen)] != nil
    }

    func screenID(for screen: NSScreen) -> String {
        if let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return screenNumber.stringValue
        }
        return UUID().uuidString
    }

    func restartTimer(for screen: NSScreen) {
        startTimer(for: screen)
    }

    private func startTimer(for screen: NSScreen) {
        let id = screenID(for: screen)
        timers[id]?.invalidate()
        timers.removeValue(forKey: id)
        nextFireDates.removeValue(forKey: id)

        let context = PersistenceController.shared.mainContext
        let displayRepo = DisplaySettingRepository(context: context)

        // Respect per-display Auto Rotate toggle
        guard displayRepo.autoRotate(for: id) else {
            return
        }

        let interval = displayRepo.fetch(for: id)?.changeInterval ?? Constants.defaultSchedulingInterval

        let nextDate = Date().addingTimeInterval(interval)
        nextFireDates[id] = nextDate

        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.nextFireDates[id] = Date().addingTimeInterval(interval)
                if let targetScreen = NSScreen.screens.first(where: { self.screenID(for: $0) == id }) {
                    self.scheduleNext(for: targetScreen)
                }
            }
        }
        timers[id] = timer
    }

    func refreshWallpaper(for screen: NSScreen) {
        scheduleNext(for: screen)
        startTimer(for: screen)
    }

    private func scheduleNext(for screen: NSScreen) {
        let id = screenID(for: screen)
        let isRandom = displaySettingRepo.isRandom(for: id)
        let currentCursor = sequentialCursors[id] ?? -1

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            let context = PersistenceController.shared.newBackgroundContext()

            let result = context.performAndWait { () -> (NSManagedObjectID?, Int?) in
                if isRandom {
                    if let collection = self.selectCollection(in: context),
                       let image = self.selectImage(from: collection) {
                        return (image.objectID, nil)
                    }
                    return (nil, nil)
                } else {
                    return self.selectNextSequentialImage(after: currentCursor, in: context)
                }
            }

            await MainActor.run {
                if let nextCursor = result.1 {
                    self.setSequentialCursor(nextCursor, for: id)
                }

                if let objectID = result.0 {
                    let mainContext = PersistenceController.shared.mainContext
                    if let image = try? mainContext.existingObject(with: objectID) as? WallpaperImage {
                        if let targetScreen = NSScreen.screens.first(where: { self.screenID(for: $0) == id }) {
                            self.setWallpaper(image, for: targetScreen)
                        }
                    }
                } else {
                    NotificationCenter.default.post(name: .allImagesBlocked, object: nil)
                }
            }
        }
    }

    private func setSequentialCursor(_ cursor: Int, for screenID: String) {
        sequentialCursors[screenID] = cursor
    }

    nonisolated private func selectNextSequentialImage(after cursor: Int, in context: NSManagedObjectContext) -> (NSManagedObjectID?, Int?) {
        let repo = CollectionRepository(context: context)
        let collections = repo.fetchAll().sorted {
            ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast)
        }

        var orderedImages: [WallpaperImage] = []
        var seen = Set<NSManagedObjectID>()

        for collection in collections {
            guard let images = collection.images?.allObjects as? [WallpaperImage] else { continue }
            let sorted = images
                .filter { !$0.isBlocked }
                .sorted {
                    let lhsName = $0.fileName ?? $0.url?.lastPathComponent ?? ""
                    let rhsName = $1.fileName ?? $1.url?.lastPathComponent ?? ""
                    return lhsName.localizedStandardCompare(rhsName) == .orderedAscending
                }
            for image in sorted where !seen.contains(image.objectID) {
                seen.insert(image.objectID)
                orderedImages.append(image)
            }
        }

        guard !orderedImages.isEmpty else { return (nil, nil) }
        let nextIndex = (cursor + 1) % orderedImages.count
        return (orderedImages[nextIndex].objectID, nextIndex)
    }

    @objc private func screensDidChange() {
        let currentScreens = NSScreen.screens
        var currentScreenIDs = Set<String>()
        var screenMapping = [String: NSScreen]()

        for screen in currentScreens {
            let id = screenID(for: screen)
            currentScreenIDs.insert(id)
            screenMapping[id] = screen
        }

        let existingScreenIDs = Set(timers.keys)

        let newScreens = currentScreenIDs.subtracting(existingScreenIDs)
        let removedScreens = existingScreenIDs.subtracting(currentScreenIDs)

        for id in removedScreens {
            timers[id]?.invalidate()
            timers.removeValue(forKey: id)
            nextFireDates.removeValue(forKey: id)
        }

        for id in newScreens {
            if let screen = screenMapping[id] {
                startTimer(for: screen)
            }
        }
    }

    // MARK: - Layer 1: Select Collection

    nonisolated private func selectCollection(in context: NSManagedObjectContext) -> Collection? {
        let repo = CollectionRepository(context: context)
        let allCollections = repo.fetchAll()

        // Filter out collections where ALL images are blocked or empty
        let validCollections = allCollections.filter { collection in
            guard let images = collection.images?.allObjects as? [WallpaperImage], !images.isEmpty else {
                return false
            }
            return images.contains { !$0.isBlocked }
        }

        if validCollections.isEmpty { return nil }

        // Blend collection preference weight with uniform weight based on Advanced > collectionWeightRatio
        let ratio = min(max(UserDefaults.standard.object(forKey: "collectionWeightRatio") as? Double ?? Constants.defaultCollectionWeightRatio, 0.0), 1.0)
        let weights = validCollections.map { col -> Double in
            let pref = max(Double(col.preferenceLevel), 1.0)
            return pref * ratio + 50.0 * (1.0 - ratio)
        }
        let totalWeight = weights.reduce(0.0, +)
        guard totalWeight > 0 else { return validCollections.randomElement() }

        var randomValue = Double.random(in: 0..<totalWeight)
        for (index, collection) in validCollections.enumerated() {
            randomValue -= weights[index]
            if randomValue <= 0 {
                return collection
            }
        }

        return validCollections.last
    }

    // MARK: - Layer 2: Select Image

    nonisolated private func selectImage(from collection: Collection) -> WallpaperImage? {
        guard let allImages = collection.images?.allObjects as? [WallpaperImage] else { return nil }
        let validImages = allImages.filter { !$0.isBlocked }

        if validImages.isEmpty { return nil }

        let weights = validImages.map { imageWeight(for: $0) }
        let totalWeight = weights.reduce(0.0, +)

        guard totalWeight > 0 else { return validImages.randomElement() }

        var randomValue = Double.random(in: 0..<totalWeight)
        for (index, image) in validImages.enumerated() {
            randomValue -= weights[index]
            if randomValue <= 0 {
                return image
            }
        }

        return validImages.last
    }

    nonisolated private func imageWeight(for image: WallpaperImage) -> Double {
        let collectionRatio = min(max(UserDefaults.standard.object(forKey: "collectionWeightRatio") as? Double ?? Constants.defaultCollectionWeightRatio, 0.0), 1.0)
        let imageRatio = 1.0 - collectionRatio
        // Scale the individual rating influence by (1 - collectionWeightRatio)
        var base = 50.0 + Double(image.rating) * (0.5 + imageRatio)

        let decayInterval = UserDefaults.standard.object(forKey: "decayInterval") as? TimeInterval ?? Constants.defaultDecayInterval

        if let lastAccess = image.lastAccessDate, Date().timeIntervalSince(lastAccess) < decayInterval {
            base *= Constants.recentAccessPenalty
        }

        if image.accessCount > Constants.accessCountThreshold {
            base *= Constants.accessFrequencyPenalty
        }

        return max(base, Constants.minimumImageWeight)
    }

    // MARK: - Set Wallpaper

    private func setWallpaper(_ image: WallpaperImage, for screen: NSScreen) {
        guard let url = image.url else { return }

        do {
            let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                .allowClipping: true
            ]

            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)

            let context = PersistenceController.shared.mainContext
            let repo = WallpaperImageRepository(context: context)
            repo.updateLastAccess(image)

            NotificationCenter.default.post(
                name: .wallpaperDidChange,
                object: nil,
                userInfo: ["screen": screen, "wallpaperImage": image]
            )
        } catch {
            print("Failed to set wallpaper: \(error)")
        }
    }
}
