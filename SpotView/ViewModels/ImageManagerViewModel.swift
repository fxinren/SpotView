import Foundation
import CoreData
import Combine
import SwiftUI

enum ViewMode {
    case list
    case grid
    case gallery
}

@MainActor
class ImageManagerViewModel: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    @Published var collections: [Collection] = []
    @Published var imageSources: [ImageSource] = []

    @Published var selectedImageSource: ImageSource? {
        didSet {
            if oldValue != selectedImageSource {
                currentPage = 0
                images.removeAll()
                selectedImageIDs.removeAll()
                if let source = selectedImageSource {
                    loadImages(for: source)
                }
            }
        }
    }

    @Published var images: [WallpaperImage] = []
    @Published var selectedImageIDs: Set<NSManagedObjectID> = []
    @Published var viewMode: ViewMode = .grid
    @Published var isDraggingBadge: Bool = false

    private var lastSelectedImageID: NSManagedObjectID?
    private var currentPage: Int = 0
    private var isFetching = false

    private var collectionController: NSFetchedResultsController<Collection>!
    private var sourceController: NSFetchedResultsController<ImageSource>!

    override init() {
        super.init()
        let context = PersistenceController.shared.mainContext

        let req1: NSFetchRequest<Collection> = Collection.fetchRequest()
        req1.predicate = NSPredicate(format: "sourceType == 0") // Manual combinations
        req1.sortDescriptors = [NSSortDescriptor(keyPath: \Collection.managerSortOrder, ascending: true)]
        collectionController = NSFetchedResultsController(
            fetchRequest: req1,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        collectionController.delegate = self
        try? collectionController.performFetch()

        let req2: NSFetchRequest<ImageSource> = ImageSource.fetchRequest()
        req2.sortDescriptors = [NSSortDescriptor(keyPath: \ImageSource.name, ascending: true)]
        sourceController = NSFetchedResultsController(
            fetchRequest: req2,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        sourceController.delegate = self
        try? sourceController.performFetch()

        updateState()
    }

    nonisolated func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        Task { @MainActor in
            self.updateState()
        }
    }

    private func updateState() {
        collections = collectionController.fetchedObjects ?? []
        imageSources = sourceController.fetchedObjects ?? []

        // Default to selecting the first image source when available
        if selectedImageSource == nil, let firstSource = imageSources.first {
            selectedImageSource = firstSource
        } else if let current = selectedImageSource, !imageSources.contains(current) {
            selectedImageSource = imageSources.first
        }
    }

    func loadImages(for source: ImageSource) {
        guard !isFetching else { return }
        isFetching = true

        let repo = WallpaperImageRepository(context: PersistenceController.shared.mainContext)
        let newImages = repo.fetchAll(in: source, offset: currentPage * Constants.imageManagerPageSize, limit: Constants.imageManagerPageSize)

        if currentPage == 0 {
            images = newImages
        } else {
            images.append(contentsOf: newImages)
        }

        isFetching = false
    }

    func loadNextPageIfNeeded(near image: WallpaperImage) {
        guard let source = selectedImageSource else { return }

        if let index = images.firstIndex(of: image) {
            if index >= images.count - 20 {
                if images.count == (currentPage + 1) * Constants.imageManagerPageSize {
                    currentPage += 1
                    loadImages(for: source)
                }
            }
        }
    }

    func selectImage(_ image: WallpaperImage, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) {
        let clickedID = image.objectID

        if modifiers.contains(.command) {
            if selectedImageIDs.contains(clickedID) {
                selectedImageIDs.remove(clickedID)
            } else {
                selectedImageIDs.insert(clickedID)
            }
            lastSelectedImageID = clickedID
        } else if modifiers.contains(.shift),
                  let anchorID = lastSelectedImageID,
                  let anchorIndex = images.firstIndex(where: { $0.objectID == anchorID }),
                  let clickedIndex = images.firstIndex(where: { $0.objectID == clickedID }) {
            let lower = min(anchorIndex, clickedIndex)
            let upper = max(anchorIndex, clickedIndex)
            selectedImageIDs = Set(images[lower...upper].map { $0.objectID })
        } else {
            selectedImageIDs = [clickedID]
            lastSelectedImageID = clickedID
        }
    }

    func handleKeyPress(_ key: Int) {
        let index = key - 1
        guard index >= 0 && index < collections.count else { return }

        let targetCollection = collections[index]
        let context = PersistenceController.shared.mainContext

        var changed = false
        for objectID in selectedImageIDs {
            if let image = try? context.existingObject(with: objectID) as? WallpaperImage {
                let currentCollections = image.collections as? Set<Collection> ?? []
                if currentCollections.contains(targetCollection) {
                    image.removeFromCollections(targetCollection)
                } else {
                    image.addToCollections(targetCollection)
                }
                changed = true
            }
        }

        if changed {
            try? context.save()
            objectWillChange.send()
        }
    }

    func addSelectedImages(to collection: Collection) {
        let context = PersistenceController.shared.mainContext
        var changed = false
        for objectID in selectedImageIDs {
            if let image = try? context.existingObject(with: objectID) as? WallpaperImage {
                image.addToCollections(collection)
                changed = true
            }
        }
        if changed {
            try? context.save()
            objectWillChange.send()
        }
    }

    func removeSelectedImage(_ image: WallpaperImage, from collection: Collection) {
        let context = PersistenceController.shared.mainContext
        image.removeFromCollections(collection)
        try? context.save()
        objectWillChange.send()
    }

    func reorderCollections(_ reordered: [Collection]) {
        let context = PersistenceController.shared.mainContext
        let repo = CollectionRepository(context: context)
        repo.updateManagerSortOrder(reordered)
    }
}
