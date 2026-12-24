import Foundation
import CoreData
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

enum ThumbnailSize: String {
    case thumbnail = "thumbnail"
    case medium = "medium"

    var dimensions: CGSize {
        switch self {
        case .thumbnail:
            return CGSize(width: 120, height: 80)
        case .medium:
            return CGSize(width: 220, height: 220)
        }
    }
}

class ThumbnailService {
    static var shared: ThumbnailService!
    static let customCacheDirectoryKey = "customCacheDirectory"

    static var defaultCacheBaseDirectory: URL {
        let paths = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        return paths[0].appendingPathComponent("SpotView", isDirectory: true)
    }

    private let wallpaperImageRepo: WallpaperImageRepository
    private let highPriorityQueue: OperationQueue
    private let lowPriorityQueue: OperationQueue

    var cacheBaseDirectory: URL {
        if let customPath = UserDefaults.standard.string(forKey: Self.customCacheDirectoryKey),
           !customPath.isEmpty {
            return URL(fileURLWithPath: customPath, isDirectory: true)
        }
        return Self.defaultCacheBaseDirectory
    }

    var cacheDirectory: URL {
        cacheBaseDirectory.appendingPathComponent("Thumbnails", isDirectory: true)
    }

    init(wallpaperImageRepo: WallpaperImageRepository) {
        self.wallpaperImageRepo = wallpaperImageRepo
        highPriorityQueue = OperationQueue()
        highPriorityQueue.maxConcurrentOperationCount = 2
        highPriorityQueue.qualityOfService = .userInitiated

        lowPriorityQueue = OperationQueue()
        lowPriorityQueue.maxConcurrentOperationCount = 1
        lowPriorityQueue.qualityOfService = .background

        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func updateCacheBaseDirectory(_ url: URL) {
        UserDefaults.standard.set(url.path, forKey: Self.customCacheDirectoryKey)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func resetCacheBaseDirectory() {
        UserDefaults.standard.removeObject(forKey: Self.customCacheDirectoryKey)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func thumbnailPath(for image: WallpaperImage, size: ThumbnailSize) -> URL {
        let idString = image.id?.uuidString ?? UUID().uuidString
        let fileName = "\(idString)_\(size.rawValue).jpg"
        return cacheDirectory.appendingPathComponent(fileName)
    }

    func generateThumbnailUrgent(for image: WallpaperImage) async {
        guard let id = image.id, let url = image.url else { return }

        // Cancel if pending in low priority queue
        for operation in lowPriorityQueue.operations {
            if operation.name == id.uuidString {
                operation.cancel()
            }
        }

        // Use objectID for thread-safe core data access
        let objectID = image.objectID

        let operation = BlockOperation { [weak self] in
            guard let self = self else { return }
            self.generateThumbnail(forObjectID: objectID, fileURL: url, imageID: id, size: .medium)
            self.generateThumbnail(forObjectID: objectID, fileURL: url, imageID: id, size: .thumbnail)
            self.updateImageState(objectID: objectID, imageID: id)
        }
        operation.name = id.uuidString
        highPriorityQueue.addOperation(operation)
    }

    func generateThumbnails(for images: [WallpaperImage]) async {
        for image in images {
            guard let id = image.id, let url = image.url else { continue }
            let objectID = image.objectID

            let operation = BlockOperation { [weak self] in
                guard let self = self else { return }
                // Avoid redundant generation or duplicate tasks if possible,
                // but per spec simply add to queue and generate both sizes
                self.generateThumbnail(forObjectID: objectID, fileURL: url, imageID: id, size: .medium)
                self.generateThumbnail(forObjectID: objectID, fileURL: url, imageID: id, size: .thumbnail)
                self.updateImageState(objectID: objectID, imageID: id)
            }
            operation.name = id.uuidString
            lowPriorityQueue.addOperation(operation)
        }
    }

    func deleteThumbnails(for image: WallpaperImage) {
        let mediumURL = thumbnailPath(for: image, size: .medium)
        let thumbnailURL = thumbnailPath(for: image, size: .thumbnail)

        try? FileManager.default.removeItem(at: mediumURL)
        try? FileManager.default.removeItem(at: thumbnailURL)
    }

    private func generateThumbnail(forObjectID objectID: NSManagedObjectID, fileURL: URL, imageID: UUID, size: ThumbnailSize) {
        let targetDimensions = size.dimensions
        let maxPixelSize = max(targetDimensions.width, targetDimensions.height)

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        guard let imageSource = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            return
        }

        let destURL = getCachePath(for: imageID, size: size)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        guard let destination = CGImageDestinationCreateWithURL(destURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            return
        }

        let destOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.8
        ]

        CGImageDestinationAddImage(destination, cgImage, destOptions as CFDictionary)
        CGImageDestinationFinalize(destination)
    }

    private func getCachePath(for imageID: UUID, size: ThumbnailSize) -> URL {
        let fileName = "\(imageID.uuidString)_\(size.rawValue).jpg"
        return cacheDirectory.appendingPathComponent(fileName)
    }

    private func updateImageState(objectID: NSManagedObjectID, imageID: UUID) {
        let backgroundContext = PersistenceController.shared.newBackgroundContext()
        backgroundContext.perform {
            if let image = try? backgroundContext.existingObject(with: objectID) as? WallpaperImage {
                let thumbnailURL = self.getCachePath(for: imageID, size: .medium)
                image.thumbnailPath = thumbnailURL.path
                image.needsThumbnailGeneration = false
                try? backgroundContext.save()
            }
        }
    }
}
