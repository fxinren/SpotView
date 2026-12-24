import Foundation
import CoreData

@objc(Collection)
public class Collection: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Collection> {
        return NSFetchRequest<Collection>(entityName: "Collection")
    }

    @NSManaged public var color: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var id: UUID?
    @NSManaged public var managerSortOrder: Int16
    @NSManaged public var preferenceLevel: Int16
    @NSManaged public var sourceType: Int16
    @NSManaged public var topic: String?
    @NSManaged public var images: NSSet?
    @NSManaged public var sourceImageSource: ImageSource?
}

extension Collection {
    @objc(addImagesObject:)
    @NSManaged public func addToImages(_ value: WallpaperImage)

    @objc(removeImagesObject:)
    @NSManaged public func removeFromImages(_ value: WallpaperImage)

    @objc(addImages:)
    @NSManaged public func addToImages(_ values: NSSet)

    @objc(removeImages:)
    @NSManaged public func removeFromImages(_ values: NSSet)
}

@objc(DisplaySetting)
public class DisplaySetting: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<DisplaySetting> {
        return NSFetchRequest<DisplaySetting>(entityName: "DisplaySetting")
    }

    @NSManaged public var changeInterval: Double
    @NSManaged public var id: UUID?
    @NSManaged public var screenID: String?
}

@objc(ImageSource)
public class ImageSource: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<ImageSource> {
        return NSFetchRequest<ImageSource>(entityName: "ImageSource")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var path: URL?
    @NSManaged public var type: String?
    @NSManaged public var useAsCollection: Bool
    @NSManaged public var derivedCollections: NSSet?
    @NSManaged public var images: NSSet?
}

extension ImageSource {
    @objc(addDerivedCollectionsObject:)
    @NSManaged public func addToDerivedCollections(_ value: Collection)

    @objc(removeDerivedCollectionsObject:)
    @NSManaged public func removeFromDerivedCollections(_ value: Collection)

    @objc(addDerivedCollections:)
    @NSManaged public func addToDerivedCollections(_ values: NSSet)

    @objc(removeDerivedCollections:)
    @NSManaged public func removeFromDerivedCollections(_ values: NSSet)

    @objc(addImagesObject:)
    @NSManaged public func addToImages(_ value: WallpaperImage)

    @objc(removeImagesObject:)
    @NSManaged public func removeFromImages(_ value: WallpaperImage)

    @objc(addImages:)
    @NSManaged public func addToImages(_ values: NSSet)

    @objc(removeImages:)
    @NSManaged public func removeFromImages(_ values: NSSet)
}

@objc(WallpaperImage)
public class WallpaperImage: NSManagedObject {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<WallpaperImage> {
        return NSFetchRequest<WallpaperImage>(entityName: "WallpaperImage")
    }

    @NSManaged public var accessCount: Int32
    @NSManaged public var fileName: String?
    @NSManaged public var fileSize: Int64
    @NSManaged public var id: UUID?
    @NSManaged public var isBlocked: Bool
    @NSManaged public var lastAccessDate: Date?
    @NSManaged public var needsThumbnailGeneration: Bool
    @NSManaged public var rating: Int16
    @NSManaged public var resolution: String?
    @NSManaged public var thumbnailPath: String?
    @NSManaged public var url: URL?
    @NSManaged public var collections: NSSet?
    @NSManaged public var source: ImageSource?
}

extension WallpaperImage {
    @objc(addCollectionsObject:)
    @NSManaged public func addToCollections(_ value: Collection)

    @objc(removeCollectionsObject:)
    @NSManaged public func removeFromCollections(_ value: Collection)

    @objc(addCollections:)
    @NSManaged public func addToCollections(_ values: NSSet)

    @objc(removeCollections:)
    @NSManaged public func removeFromCollections(_ values: NSSet)
}
