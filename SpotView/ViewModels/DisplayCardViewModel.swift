import Foundation
import AppKit
import ImageIO

@MainActor
class DisplayCardViewModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var screen: NSScreen
    @Published var currentWallpaper: WallpaperImage?
    @Published var thumbnailImage: NSImage?
    @Published var fallbackURL: URL?
    @Published var fallbackResolution: String?
    @Published var fallbackFileSize: Int64 = 0
    @Published var fallbackCapturedDate: String?
    @Published var fallbackGPSLocation: String?
    private var fallbackGPSCoords: (lat: Double, lon: Double)?

    @Published var isLiked: Bool = false
    @Published var isDisliked: Bool = false
    @Published var showBlockAlert: Bool = false
    weak var container: AppContainer?

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter
    }()

    init(screen: NSScreen, container: AppContainer? = nil) {
        self.screen = screen
        self.container = container

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWallpaperChange),
            name: .wallpaperDidChange,
            object: nil
        )

        loadInitialWallpaper()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleWallpaperChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let changedScreen = userInfo["screen"] as? NSScreen,
              let newImage = userInfo["wallpaperImage"] as? WallpaperImage else {
            return
        }

        // Compare displays by NSScreenNumber instead of NSScreen object identity
        let changedID = WallpaperScheduler.shared?.screenID(for: changedScreen)
        let myID = WallpaperScheduler.shared?.screenID(for: self.screen)
        guard changedID != nil, changedID == myID else {
            return
        }

        updateWallpaper(newImage)
    }

    func refresh() {
        WallpaperScheduler.shared.refreshWallpaper(for: screen)
    }

    func like() {
        guard let image = currentWallpaper else { return }

        if isLiked {
            image.rating = 0
            isLiked = false
        } else {
            image.rating = Constants.defaultLikeRating
            isLiked = true
            isDisliked = false
        }

        saveContext()
    }

    func dislike() {
        guard let image = currentWallpaper else { return }

        if isDisliked {
            image.rating = 0
            isDisliked = false
        } else {
            image.rating = Constants.defaultDislikeRating
            isDisliked = true
            isLiked = false
        }

        saveContext()
    }

    func requestBlock() {
        showBlockAlert = true
    }

    func confirmBlock() {
        guard let image = currentWallpaper else { return }
        image.isBlocked = true
        showBlockAlert = false
        saveContext()

        refresh() // immediately refresh since this is blocked
    }

    var displayURL: URL? {
        currentWallpaper?.url ?? fallbackURL
    }

    var displayPath: String? {
        displayURL?.path
    }

    var displayResolution: String? {
        if let res = currentWallpaper?.resolution, !res.isEmpty {
            return res
        }
        return fallbackResolution
    }

    var displayFileSize: String? {
        let size: Int64
        if let wallpaper = currentWallpaper, wallpaper.fileSize > 0 {
            size = wallpaper.fileSize
        } else {
            size = fallbackFileSize
        }
        guard size > 0 else { return nil }
        return Self.byteFormatter.string(fromByteCount: size)
    }

    func copyPath() {
        guard let path = displayPath else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
    }

    func nextFireDate() -> Date? {
        WallpaperScheduler.shared?.nextFireDate(for: screen)
    }

    func isScheduling() -> Bool {
        WallpaperScheduler.shared?.isScheduling(for: screen) ?? false
    }

    func openLocationInMaps() {
        guard let coords = fallbackGPSCoords,
              let url = URL(string: "https://maps.apple.com/?ll=\(coords.lat),\(coords.lon)") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func updateWallpaper(_ image: WallpaperImage) {
        currentWallpaper = image
        fallbackURL = image.url
        fallbackResolution = nil
        fallbackFileSize = 0
        fallbackCapturedDate = nil
        fallbackGPSLocation = nil
        fallbackGPSCoords = nil
        isLiked = image.rating > 0
        isDisliked = image.rating < 0

        loadThumbnail()
        if let url = image.url {
            loadFallbackMetadataIfNeeded(from: url)
        }
    }

    func syncWithSystemWallpaperIfNeeded() {
        let targetScreen: NSScreen
        if let myID = WallpaperScheduler.shared?.screenID(for: self.screen),
           let matched = NSScreen.screens.first(where: { WallpaperScheduler.shared?.screenID(for: $0) == myID }) {
            targetScreen = matched
        } else {
            targetScreen = self.screen
        }

        guard let systemURL = NSWorkspace.shared.desktopImageURL(for: targetScreen) else { return }

        if let currentURL = displayURL?.standardizedFileURL,
           currentURL == systemURL.standardizedFileURL,
           thumbnailImage != nil {
            return
        }

        fallbackURL = systemURL
        fallbackResolution = nil
        fallbackFileSize = 0
        fallbackCapturedDate = nil
        fallbackGPSLocation = nil
        fallbackGPSCoords = nil

        if let repo = container?.wallpaperImageRepo, let existing = repo.fetch(by: systemURL) {
            updateWallpaper(existing)
            return
        }

        // Fallback to reading the current system wallpaper directly when not in Core Data
        currentWallpaper = nil
        isLiked = false
        isDisliked = false
        loadFallbackMetadataIfNeeded(from: systemURL)
        loadPreviewImage(from: systemURL)
    }

    private func loadInitialWallpaper() {
        syncWithSystemWallpaperIfNeeded()
    }

    private func loadFallbackMetadataIfNeeded(from url: URL) {
        if (currentWallpaper?.fileSize ?? 0) == 0,
           let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
           let fileSize = values.fileSize {
            fallbackFileSize = Int64(fileSize)
        }

        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            if (currentWallpaper?.resolution ?? "").isEmpty,
               let width = props[kCGImagePropertyPixelWidth] as? Int,
               let height = props[kCGImagePropertyPixelHeight] as? Int {
                let numberFormatter = NumberFormatter()
                numberFormatter.numberStyle = .decimal
                let wStr = numberFormatter.string(from: NSNumber(value: width)) ?? "\(width)"
                let hStr = numberFormatter.string(from: NSNumber(value: height)) ?? "\(height)"
                fallbackResolution = "\(wStr)x\(hStr)"
            }

            // Parse EXIF/TIFF capture date if present
            let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
            let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
            let rawDate = (exif?[kCGImagePropertyExifDateTimeOriginal] as? String)
                ?? (exif?[kCGImagePropertyExifDateTimeDigitized] as? String)
                ?? (tiff?[kCGImagePropertyTIFFDateTime] as? String)
            if let rawDate = rawDate, !rawDate.isEmpty {
                let parser = DateFormatter()
                parser.locale = Locale(identifier: "en_US_POSIX")
                parser.dateFormat = "yyyy:MM:dd HH:mm:ss"
                if let date = parser.date(from: rawDate) {
                    let display = DateFormatter()
                    display.dateFormat = "yyyy-MM-dd HH:mm"
                    fallbackCapturedDate = display.string(from: date)
                } else {
                    fallbackCapturedDate = rawDate
                }
            }

            // Parse GPS coordinates if present
            if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
               let latNum = gps[kCGImagePropertyGPSLatitude] as? NSNumber,
               let lonNum = gps[kCGImagePropertyGPSLongitude] as? NSNumber {
                let rawLat = latNum.doubleValue
                let rawLon = lonNum.doubleValue
                let latRef = (gps[kCGImagePropertyGPSLatitudeRef] as? String)?.uppercased() ?? "N"
                let lonRef = (gps[kCGImagePropertyGPSLongitudeRef] as? String)?.uppercased() ?? "E"
                let signedLat = latRef == "S" ? -abs(rawLat) : abs(rawLat)
                let signedLon = lonRef == "W" ? -abs(rawLon) : abs(rawLon)
                fallbackGPSCoords = (signedLat, signedLon)
                fallbackGPSLocation = String(format: "%.4f° %@, %.4f° %@", abs(rawLat), latRef, abs(rawLon), lonRef)
            }
        }
    }

    private func loadThumbnail() {
        guard let image = currentWallpaper else {
            return
        }

        // Prefer a single swap to the sharp source preview so we never double-transition
        // (blurry 220px -> sharp 720px) or flash nil/ProgressView.
        if let url = image.url {
            let fallbackPath = ThumbnailService.shared.thumbnailPath(for: image, size: .medium)
            loadPreviewImage(from: url, fallbackThumbnailPath: fallbackPath)
            return
        }

        let path = ThumbnailService.shared.thumbnailPath(for: image, size: .medium)
        if FileManager.default.fileExists(atPath: path.path),
           let cached = NSImage(contentsOf: path) {
            thumbnailImage = cached
        }
    }

    private func loadPreviewImage(from url: URL, fallbackThumbnailPath: URL? = nil) {
        Task.detached(priority: .userInitiated) { [weak self] in
            let cgImage: CGImage? = {
                if let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceThumbnailMaxPixelSize: 720,
                        kCGImageSourceCreateThumbnailWithTransform: true
                    ]
                    if let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                        return decoded
                    }
                }
                if let fallbackPath = fallbackThumbnailPath,
                   FileManager.default.fileExists(atPath: fallbackPath.path),
                   let source = CGImageSourceCreateWithURL(fallbackPath as CFURL, nil) {
                    return CGImageSourceCreateImageAtIndex(source, 0, nil)
                }
                return nil
            }()

            await MainActor.run { [weak self] in
                guard let self = self else { return }
                if self.fallbackURL == url || self.currentWallpaper?.url == url {
                    if let cgImage = cgImage {
                        self.thumbnailImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
                    } else if let direct = NSImage(contentsOf: url) {
                        self.thumbnailImage = direct
                    }
                }
            }
        }
    }

    private func saveContext() {
        let context = PersistenceController.shared.mainContext
        if context.hasChanges {
            try? context.save()
        }
    }
}
