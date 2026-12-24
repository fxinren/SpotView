import Foundation
import CoreData

class ImageSourceRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func fetchAll() -> [ImageSource] {
        let request: NSFetchRequest<ImageSource> = ImageSource.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \ImageSource.name, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    func fetch(by id: UUID) -> ImageSource? {
        let request: NSFetchRequest<ImageSource> = ImageSource.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    func add(path: URL, name: String) -> ImageSource {
        let source = ImageSource(context: context)
        source.id = UUID()
        source.path = path
        source.name = name
        source.type = "local"
        source.useAsCollection = false
        try? context.save()
        return source
    }

    func rename(_ source: ImageSource, to name: String) {
        source.name = name
        try? context.save()
    }

    func setAsCollection(_ source: ImageSource, enabled: Bool) {
        source.useAsCollection = enabled
        try? context.save()
    }

    func delete(_ source: ImageSource) {
        // IMPORTANT: Before deleting, call ThumbnailService.shared.deleteThumbnails(for:)
        // for every image in source.images to clean up disk cache files
        if let images = source.images?.allObjects as? [WallpaperImage] {
            for image in images {
                ThumbnailService.shared.deleteThumbnails(for: image)
            }
        }

        context.delete(source)
        try? context.save()
    }
}
