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

final class ThumbnailService: @unchecked Sendable {
    static var shared: ThumbnailService!
    static let customCacheDirectoryKey = "customCacheDirectory"

    static var defaultCacheBaseDirectory: URL {
        let paths = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        return paths[0].appendingPathComponent("SpotView", isDirectory: true)
    }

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

    init(wallpaperImageRepo: WallpaperImageRepository? = nil) {
        _ = wallpaperImageRepo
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

        let objectID = image.objectID

        let operation = BlockOperation { [weak self] in
            guard let self = self else { return }
            let targetDir = self.cacheDirectory
            autoreleasepool {
                self.generateBothThumbnails(fileURL: url, imageID: id, in: targetDir)
                self.updateImageState(objectID: objectID, imageID: id, in: targetDir)
            }
        }
        operation.name = id.uuidString
        highPriorityQueue.addOperation(operation)
    }

    private final class ProgressCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        func increment() -> Int {
            lock.lock()
            defer { lock.unlock() }
            count += 1
            return count
        }
    }

    func generateThumbnails(for images: [WallpaperImage], sourceObjectID: NSManagedObjectID? = nil) async {
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)

        let total = images.count
        guard total > 0 else { return }

        let counter = ProgressCounter()

        for image in images {
            guard let id = image.id, let url = image.url else {
                if let sourceObjectID = sourceObjectID {
                    let current = counter.increment()
                    if current == total {
                        DispatchQueue.main.async {
                            NotificationCenter.default.post(
                                name: .thumbnailGenerationProgress,
                                object: nil,
                                userInfo: ["sourceID": sourceObjectID, "done": current, "total": total]
                            )
                        }
                    }
                }
                continue
            }
            let objectID = image.objectID

            let operation = BlockOperation { [weak self] in
                guard let self = self else { return }
                let startTime = CFAbsoluteTimeGetCurrent()
                let targetDir = self.cacheDirectory
                autoreleasepool {
                    self.generateBothThumbnails(fileURL: url, imageID: id, in: targetDir)
                    self.updateImageState(objectID: objectID, imageID: id, in: targetDir)
                }

                if let sourceObjectID = sourceObjectID {
                    let current = counter.increment()
                    DispatchQueue.main.async {
                        NotificationCenter.default.post(
                            name: .thumbnailGenerationProgress,
                            object: nil,
                            userInfo: ["sourceID": sourceObjectID, "done": current, "total": total]
                        )
                    }
                }

                // Adaptive duty-cycle throttle to keep background CPU usage well under 10%
                let elapsed = CFAbsoluteTimeGetCurrent() - startTime
                let sleepDuration = min(max(0.08, elapsed * 9.0), 1.5)
                Thread.sleep(forTimeInterval: sleepDuration)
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

    /// Decodes the source image once to produce both medium and thumbnail JPEGs, cutting CPU & I/O in half.
    private func generateBothThumbnails(fileURL: URL, imageID: UUID, in targetDir: URL) {
        let mediumMax = max(ThumbnailSize.medium.dimensions.width, ThumbnailSize.medium.dimensions.height)
        let thumbMax = max(ThumbnailSize.thumbnail.dimensions.width, ThumbnailSize.thumbnail.dimensions.height)

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: mediumMax
        ]

        guard let imageSource = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let mediumImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            return
        }

        writeJPEG(mediumImage, to: getCachePath(for: imageID, size: .medium, in: targetDir))

        if let smallImage = downscale(mediumImage, maxPixelSize: thumbMax) {
            writeJPEG(smallImage, to: getCachePath(for: imageID, size: .thumbnail, in: targetDir))
        } else {
            writeJPEG(mediumImage, to: getCachePath(for: imageID, size: .thumbnail, in: targetDir))
        }
    }

    private func downscale(_ image: CGImage, maxPixelSize: CGFloat) -> CGImage? {
        let srcW = CGFloat(image.width)
        let srcH = CGFloat(image.height)
        guard srcW > 0, srcH > 0 else { return nil }

        let scale = min(1.0, maxPixelSize / max(srcW, srcH))
        let dstW = max(1, Int((srcW * scale).rounded()))
        let dstH = max(1, Int((srcH * scale).rounded()))

        guard let colorSpace = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: dstW,
                height: dstH,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: dstW, height: dstH))
        return ctx.makeImage()
    }

    private func writeJPEG(_ image: CGImage, to destURL: URL) {
        guard let destination = CGImageDestinationCreateWithURL(destURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            return
        }
        let destOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.78
        ]
        CGImageDestinationAddImage(destination, image, destOptions as CFDictionary)
        CGImageDestinationFinalize(destination)
    }

    private func getCachePath(for imageID: UUID, size: ThumbnailSize, in targetDir: URL) -> URL {
        let fileName = "\(imageID.uuidString)_\(size.rawValue).jpg"
        return targetDir.appendingPathComponent(fileName)
    }

    private func updateImageState(objectID: NSManagedObjectID, imageID: UUID, in targetDir: URL) {
        let backgroundContext = PersistenceController.shared.newBackgroundContext()
        backgroundContext.perform {
            if let image = try? backgroundContext.existingObject(with: objectID) as? WallpaperImage {
                let thumbnailURL = self.getCachePath(for: imageID, size: .medium, in: targetDir)
                image.thumbnailPath = thumbnailURL.path
                image.needsThumbnailGeneration = false
                try? backgroundContext.save()
            }
        }
    }
}
