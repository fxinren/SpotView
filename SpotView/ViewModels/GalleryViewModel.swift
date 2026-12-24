import Foundation
import CoreData
import AppKit

enum AllSelectState {
    case all
    case partial
    case none
}

@MainActor
class GalleryViewModel: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    @Published var imageSources: [ImageSource] = []
    @Published var collections: [Collection] = []
    @Published var blockedImages: [WallpaperImage] = []
    @Published var allSelectState: AllSelectState = .none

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
