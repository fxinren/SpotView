import Foundation
import CoreData

class WallpaperImageRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func fetchAll(in source: ImageSource, offset: Int = 0, limit: Int = 0) -> [WallpaperImage] {
        let request: NSFetchRequest<WallpaperImage> = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "source == %@", source)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \WallpaperImage.fileName, ascending: true)]

        if limit > 0 {
            request.fetchOffset = offset
            request.fetchLimit = limit
        }

        return (try? context.fetch(request)) ?? []
    }

    func fetch(by url: URL) -> WallpaperImage? {
        let request: NSFetchRequest<WallpaperImage> = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "url == %@", url as CVarArg)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    func fetchBlocked() -> [WallpaperImage] {
        let request: NSFetchRequest<WallpaperImage> = WallpaperImage.fetchRequest()
        // predicate: isBlocked == true
        request.predicate = NSPredicate(format: "isBlocked == YES")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \WallpaperImage.fileName, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    func add(url: URL, in source: ImageSource) -> WallpaperImage {
        let image = WallpaperImage(context: context)
        image.id = UUID()
        image.url = url
        image.fileName = url.lastPathComponent
        image.rating = 0
        image.isBlocked = false
        image.accessCount = 0
        image.needsThumbnailGeneration = true
        image.source = source
        try? context.save()
        return image
    }

    func updateRating(_ image: WallpaperImage, rating: Int16) {
        image.rating = rating
        try? context.save()
    }

    func setBlocked(_ image: WallpaperImage, blocked: Bool) {
        image.isBlocked = blocked
        try? context.save()
    }

    func updateLastAccess(_ image: WallpaperImage) {
        image.lastAccessDate = Date()
        image.accessCount += 1
        try? context.save()
    }

    func delete(_ image: WallpaperImage) {
        // IMPORTANT: Call ThumbnailService.shared.deleteThumbnails(for:) before deleting
        ThumbnailService.shared.deleteThumbnails(for: image)
        context.delete(image)
        try? context.save()
    }
}
