import Foundation
import CoreData
import AppKit

enum AllSelectState {
    case all
    case partial
    case none
}

enum SourceScanState: Equatable {
    case idle
    case scanning
    case generatingThumbnails(done: Int, total: Int, added: Int, removed: Int)
    case completed(added: Int, removed: Int)
}

@MainActor
class GalleryViewModel: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    @Published var imageSources: [ImageSource] = []
    @Published var collections: [Collection] = []
    @Published var blockedImages: [WallpaperImage] = []
    @Published var allSelectState: AllSelectState = .none
    @Published var scanStates: [NSManagedObjectID: SourceScanState] = [:]

    private var scanObservers: [NSObjectProtocol] = []

    private var sourceController: NSFetchedResultsController<ImageSource>!
    private var collectionController: NSFetchedResultsController<Collection>!
    private var blockedController: NSFetchedResultsController<WallpaperImage>!

    override init() {
        super.init()
        let context = PersistenceController.shared.mainContext

        // ImageSource FRC
        let sourceRequest: NSFetchRequest<ImageSource> = ImageSource.fetchRequest()
        sourceRequest.sortDescriptors = [NSSortDescriptor(keyPath: \ImageSource.name, ascending: true)]
        sourceController = NSFetchedResultsController(
            fetchRequest: sourceRequest,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        sourceController.delegate = self
        try? sourceController.performFetch()

        // Collection FRC
        let collectionRequest: NSFetchRequest<Collection> = Collection.fetchRequest()
        collectionRequest.sortDescriptors = [NSSortDescriptor(keyPath: \Collection.createdAt, ascending: false)]
        collectionController = NSFetchedResultsController(
            fetchRequest: collectionRequest,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        collectionController.delegate = self
        try? collectionController.performFetch()

        // Blocked WallpaperImage FRC
        let blockedRequest: NSFetchRequest<WallpaperImage> = WallpaperImage.fetchRequest()
        blockedRequest.predicate = NSPredicate(format: "isBlocked == true")
        blockedRequest.sortDescriptors = [NSSortDescriptor(keyPath: \WallpaperImage.fileName, ascending: true)]
        blockedController = NSFetchedResultsController(
            fetchRequest: blockedRequest,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        blockedController.delegate = self
        try? blockedController.performFetch()

        updateState()

        let startObserver = NotificationCenter.default.addObserver(
            forName: .imageSourceScanStarted,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let source = notification.userInfo?["imageSource"] as? ImageSource else { return }
            let id = source.objectID
            Task { @MainActor [weak self] in
                self?.scanStates[id] = .scanning
            }
        }

        let completeObserver = NotificationCenter.default.addObserver(
            forName: .imageSourceScanCompleted,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let source = notification.userInfo?["imageSource"] as? ImageSource else { return }
            let id = source.objectID
            let added = notification.userInfo?["addedCount"] as? Int ?? 0
            let removed = notification.userInfo?["removedCount"] as? Int ?? 0
            let thumbCount = notification.userInfo?["thumbnailCount"] as? Int ?? 0

            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if thumbCount > 0 {
                    self.scanStates[id] = .generatingThumbnails(done: 0, total: thumbCount, added: added, removed: removed)
                } else {
                    self.markScanCompleted(sourceID: id, added: added, removed: removed)
                }
            }
        }

        let progressObserver = NotificationCenter.default.addObserver(
            forName: .thumbnailGenerationProgress,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let id = notification.userInfo?["sourceID"] as? NSManagedObjectID,
                  let done = notification.userInfo?["done"] as? Int,
                  let total = notification.userInfo?["total"] as? Int else { return }

            Task { @MainActor [weak self] in
                guard let self = self else { return }
                let (added, removed): (Int, Int)
                if case .generatingThumbnails(_, _, let a, let r) = self.scanStates[id] {
                    added = a
                    removed = r
                } else {
                    added = 0
                    removed = 0
                }

                if done >= total {
                    self.markScanCompleted(sourceID: id, added: added, removed: removed)
                } else {
                    self.scanStates[id] = .generatingThumbnails(done: done, total: total, added: added, removed: removed)
                }
            }
        }

        scanObservers = [startObserver, completeObserver, progressObserver]
    }

    private func markScanCompleted(sourceID: NSManagedObjectID, added: Int, removed: Int) {
        let completedState = SourceScanState.completed(added: added, removed: removed)
        scanStates[sourceID] = completedState
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if self?.scanStates[sourceID] == completedState {
                self?.scanStates[sourceID] = .idle
            }
        }
    }

    deinit {
        for observer in scanObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func scanState(for source: ImageSource) -> SourceScanState {
        scanStates[source.objectID] ?? .idle
    }

    func isScanning(_ source: ImageSource) -> Bool {
        switch scanState(for: source) {
        case .scanning, .generatingThumbnails:
            return true
        case .idle, .completed:
            return false
        }
    }

    func refreshImageSource(_ source: ImageSource) {
        guard !isScanning(source) else { return }
        scanStates[source.objectID] = .scanning
        Task {
            await ImageSourceService.shared.fullScan(source: source)
        }
    }

    nonisolated func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        Task { @MainActor in
            self.updateState()
        }
    }

    private func updateState() {
        imageSources = sourceController.fetchedObjects ?? []
        collections = collectionController.fetchedObjects ?? []
        blockedImages = blockedController.fetchedObjects ?? []

        updateAllSelectState()
    }

    // MARK: - State Management

    func updateAllSelectState() {
        guard !imageSources.isEmpty else {
            allSelectState = .none
            return
        }

        let allEnabled = imageSources.allSatisfy { $0.useAsCollection }
        let noneEnabled = imageSources.allSatisfy { !$0.useAsCollection }

        if allEnabled {
            allSelectState = .all
        } else if noneEnabled {
            allSelectState = .none
        } else {
            allSelectState = .partial
        }
    }

    // MARK: - Image Source Operations

    func addImageSource() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let url = panel.url {
            Task {
                await ImageSourceService.shared.addImageSource(path: url)
            }
        }
    }

    func deleteImageSource(_ source: ImageSource) {
        Task {
            await ImageSourceService.shared.deleteImageSource(source)
        }
    }

    func toggleAsCollection(_ source: ImageSource, enabled: Bool) {
        let context = PersistenceController.shared.mainContext
        let sourceRepo = ImageSourceRepository(context: context)
        let collectionRepo = CollectionRepository(context: context)

        sourceRepo.setAsCollection(source, enabled: enabled)

        if enabled {
            _ = collectionRepo.createFolder(for: source)
        } else {
            if let linkedCollection = collections.first(where: { $0.sourceType == 1 && $0.sourceImageSource == source }) {
                collectionRepo.delete(linkedCollection)
            }
        }
    }

    func toggleAllAsCollection(targetState: Bool) {
        for source in imageSources {
            if source.useAsCollection != targetState {
                toggleAsCollection(source, enabled: targetState)
            }
        }
    }

    func renameImageSource(_ source: ImageSource, newName: String) {
        let repo = ImageSourceRepository(context: PersistenceController.shared.mainContext)
        repo.rename(source, to: newName)
    }

    // MARK: - Collection Operations

    func createCollection(name: String) {
        let repo = CollectionRepository(context: PersistenceController.shared.mainContext)
        _ = repo.createManual(name: name)
    }

    func renameCollection(_ collection: Collection, newName: String) {
        let repo = CollectionRepository(context: PersistenceController.shared.mainContext)
        repo.rename(collection, to: newName)
    }

    func updateCollectionPreference(_ collection: Collection, level: Int) {
        let repo = CollectionRepository(context: PersistenceController.shared.mainContext)
        repo.updatePreference(collection, level: Int16(level))
    }

    func deleteCollection(_ collection: Collection) {
        let repo = CollectionRepository(context: PersistenceController.shared.mainContext)
        repo.delete(collection)
    }

    // MARK: - Blocked Images Operations

    func unblockImage(_ image: WallpaperImage) {
        let repo = WallpaperImageRepository(context: PersistenceController.shared.mainContext)
        repo.setBlocked(image, blocked: false)
    }
}
