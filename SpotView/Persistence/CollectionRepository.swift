import Foundation
import CoreData

class CollectionRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func fetchAll() -> [Collection] {
        let request: NSFetchRequest<Collection> = Collection.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Collection.createdAt, ascending: false)]
        return (try? context.fetch(request)) ?? []
    }

    func fetchAllForManager() -> [Collection] {
        let request: NSFetchRequest<Collection> = Collection.fetchRequest()
        request.predicate = NSPredicate(format: "sourceType == 0")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Collection.managerSortOrder, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    private func autoAssignColor(count: Int) -> String {
        let colors = Constants.collectionColors
        if colors.isEmpty { return "blue" }
        return colors[count % colors.count]
    }

    func createManual(name: String) -> Collection {
        let count = fetchAll().count
        let color = autoAssignColor(count: count)

        let collection = Collection(context: context)
        collection.id = UUID()
        collection.topic = name
        collection.sourceType = 0
        collection.preferenceLevel = 50
        collection.createdAt = Date()
        collection.managerSortOrder = Int16(count)
        collection.color = color

        try? context.save()
        return collection
    }

    func createFolder(for source: ImageSource) -> Collection {
        let count = fetchAll().count
        let color = autoAssignColor(count: count)

        let collection = Collection(context: context)
        collection.id = UUID()
        collection.topic = source.name ?? "New Folder"
        collection.sourceType = 1
        collection.sourceImageSource = source
        collection.preferenceLevel = 50
        collection.createdAt = Date()
        collection.managerSortOrder = Int16(count)
        collection.color = color

        try? context.save()
        return collection
    }

    func rename(_ collection: Collection, to name: String) {
        collection.topic = name
        try? context.save()
    }

    func updatePreference(_ collection: Collection, level: Int16) {
        collection.preferenceLevel = level
        try? context.save()
    }

    func updateManagerSortOrder(_ collections: [Collection]) {
        for (index, collection) in collections.enumerated() {
            collection.managerSortOrder = Int16(index)
        }
        try? context.save()
    }

    func addImage(_ image: WallpaperImage, to collection: Collection) {
        collection.addToImages(image)
        try? context.save()
    }

    func removeImage(_ image: WallpaperImage, from collection: Collection) {
        collection.removeFromImages(image)
        try? context.save()
    }

    func delete(_ collection: Collection) {
        // CRITICAL: if collection.sourceType == 1,
        // set collection.sourceImageSource?.useAsCollection = false BEFORE deleting
        // This keeps ImageSource list in sync with Collection list
        if collection.sourceType == 1 {
            collection.sourceImageSource?.useAsCollection = false
        }

        context.delete(collection)
        try? context.save()
    }
}
