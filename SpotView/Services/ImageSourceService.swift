import Foundation
import CoreData

class ImageSourceService {
    static var shared: ImageSourceService!

    private let persistenceController = PersistenceController.shared
    private let imageSourceRepo: ImageSourceRepository
    private let wallpaperImageRepo: WallpaperImageRepository
    private let thumbnailService: ThumbnailService

    init(imageSourceRepo: ImageSourceRepository, wallpaperImageRepo: WallpaperImageRepository, thumbnailService: ThumbnailService) {
        self.imageSourceRepo = imageSourceRepo
        self.wallpaperImageRepo = wallpaperImageRepo
        self.thumbnailService = thumbnailService
    }

    func addImageSource(path: URL) async {
        let context = persistenceController.mainContext
        let repository = ImageSourceRepository(context: context)

        let name = path.lastPathComponent
        // 1. Create ImageSource record (useAsCollection defaults to false in repository)
        let source = repository.add(path: path, name: name)

        // 2. Post .imageSourceScanCompleted on main thread
        await MainActor.run {
            NotificationCenter.default.post(
                name: .imageSourceScanCompleted,
                object: nil,
                userInfo: ["imageSource": source]
            )
        }

        let sourceID = source.objectID

        // 3. Trigger fullScan asynchronously
        Task.detached {
            await self.fullScan(sourceObjectID: sourceID)
        }
    }

    func deleteImageSource(_ source: ImageSource) async {
        let context = persistenceController.mainContext
        let repository = ImageSourceRepository(context: context)
        // 1. Call delete (handles thumbnail cleanup and cascade deletion)
        repository.delete(source)
    }

    func fullScan(source: ImageSource) async {
        await fullScan(sourceObjectID: source.objectID)
    }

    private func fullScan(sourceObjectID: NSManagedObjectID) async {
        await MainActor.run {
            let mainContext = self.persistenceController.mainContext
            if let mainSource = try? mainContext.existingObject(with: sourceObjectID) as? ImageSource {
                NotificationCenter.default.post(
                    name: .imageSourceScanStarted,
                    object: nil,
                    userInfo: ["imageSource": mainSource]
                )
            }
        }

        let backgroundContext = persistenceController.newBackgroundContext()

        backgroundContext.performAndWait {
            guard let bgSource = try? backgroundContext.existingObject(with: sourceObjectID) as? ImageSource,
                  let path = bgSource.path else { return }

            // 1. Scan folder at source.path for supported file types
            var diskURLs = Set<URL>()
            let fileManager = FileManager.default

            if let enumerator = fileManager.enumerator(at: path, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                for case let fileURL as URL in enumerator {
                    if Constants.supportedImageExtensions.contains(fileURL.pathExtension.lowercased()) {
                        diskURLs.insert(fileURL)
                    }
                }
            }

            // 2. Load all existing URLs from Core Data into a Set<URL>
            let imageRepo = WallpaperImageRepository(context: backgroundContext)
            let existingImages = imageRepo.fetchAll(in: bgSource)
            var dbImagesMap = [URL: WallpaperImage]()
            var dbURLs = Set<URL>()

            for image in existingImages {
                if let url = image.url {
                    dbURLs.insert(url)
                    dbImagesMap[url] = image
                }
            }

            // 3. Calculate diff
            let toAdd = diskURLs.subtracting(dbURLs)
            let toDelete = dbURLs.subtracting(diskURLs)

            // 5. Delete removed files from Core Data
            for url in toDelete {
                if let image = dbImagesMap[url] {
                    imageRepo.delete(image)
                }
            }

            // 4. Process toAdd in batches using background context
            let toAddArray = Array(toAdd)
            var newlyAddedImages = [WallpaperImage]()

            for i in stride(from: 0, to: toAddArray.count, by: Constants.importBatchSize) {
                let end = min(i + Constants.importBatchSize, toAddArray.count)
                let batch = toAddArray[i..<end]

                for url in batch {
                    let newImage = imageRepo.add(url: url, in: bgSource)
                    newlyAddedImages.append(newImage)
                }

                try? backgroundContext.save()
            }

            // Also re-queue any existing images that are missing thumbnails in the current cache directory
            let fm = FileManager.default
            var missingThumbnailIDs = [NSManagedObjectID]()
            for image in existingImages {
                if toDelete.contains(image.url ?? URL(fileURLWithPath: "")) { continue }
                let mediumURL = ThumbnailService.shared.thumbnailPath(for: image, size: .medium)
                let thumbURL = ThumbnailService.shared.thumbnailPath(for: image, size: .thumbnail)
                if image.needsThumbnailGeneration
                    || !fm.fileExists(atPath: mediumURL.path)
                    || !fm.fileExists(atPath: thumbURL.path) {
                    missingThumbnailIDs.append(image.objectID)
                }
            }

            let addedObjectIDs = newlyAddedImages.map { $0.objectID }
            let allThumbnailObjectIDs = addedObjectIDs + missingThumbnailIDs

            Task {
                await MainActor.run {
                    let mainContext = self.persistenceController.mainContext

                    let mainImages = allThumbnailObjectIDs.compactMap { try? mainContext.existingObject(with: $0) as? WallpaperImage }

                    // 6. Post .imageSourceScanCompleted on main thread (including thumbnail queue count)
                    if let mainSource = try? mainContext.existingObject(with: sourceObjectID) as? ImageSource {
                        NotificationCenter.default.post(
                            name: .imageSourceScanCompleted,
                            object: nil,
                            userInfo: [
                                "imageSource": mainSource,
                                "addedCount": toAdd.count,
                                "removedCount": toDelete.count,
                                "thumbnailCount": mainImages.count
                            ]
                        )
                    }

                    // 7. Trigger ThumbnailService.generateThumbnails
                    if !mainImages.isEmpty {
                        Task {
                            await ThumbnailService.shared.generateThumbnails(for: mainImages, sourceObjectID: sourceObjectID)
                        }
                    }
                }
            }
        }
    }

    func handleFileAdded(url: URL, in source: ImageSource) async {
        guard Constants.supportedImageExtensions.contains(url.pathExtension.lowercased()) else { return }

        let backgroundContext = persistenceController.newBackgroundContext()
        let sourceObjectID = source.objectID

        backgroundContext.performAndWait {
            guard let bgSource = try? backgroundContext.existingObject(with: sourceObjectID) as? ImageSource else { return }

            let imageRepo = WallpaperImageRepository(context: backgroundContext)

            // 2. Check not already in database
            if imageRepo.fetch(by: url) == nil {
                // 3. Add to Core Data
                let newImage = imageRepo.add(url: url, in: bgSource)
                let imageObjectID = newImage.objectID

                Task {
                    await MainActor.run {
                        let mainContext = self.persistenceController.mainContext

                        // 4. Post .imageSourceDidUpdate on main thread
                        if let mainSource = try? mainContext.existingObject(with: sourceObjectID) as? ImageSource {
                            NotificationCenter.default.post(
                                name: .imageSourceDidUpdate,
                                object: nil,
                                userInfo: ["imageSource": mainSource]
                            )
                        }

                        if let mainImage = try? mainContext.existingObject(with: imageObjectID) as? WallpaperImage {
                            // 5. Call generateThumbnailUrgent
                            Task {
                                await ThumbnailService.shared.generateThumbnailUrgent(for: mainImage)
                            }
                        }
                    }
                }
            }
        }
    }

    func handleFileRemoved(url: URL, in source: ImageSource) async {
        let backgroundContext = persistenceController.newBackgroundContext()
        let sourceObjectID = source.objectID

        backgroundContext.performAndWait {
            let imageRepo = WallpaperImageRepository(context: backgroundContext)

            // 1. Find record by URL
            if let existingImage = imageRepo.fetch(by: url) {
                // 2. Delete via repository
                imageRepo.delete(existingImage)

                Task {
                    await MainActor.run {
                        let mainContext = self.persistenceController.mainContext

                        // 3. Post .imageSourceDidUpdate on main thread
                        if let mainSource = try? mainContext.existingObject(with: sourceObjectID) as? ImageSource {
                            NotificationCenter.default.post(
                                name: .imageSourceDidUpdate,
                                object: nil,
                                userInfo: ["imageSource": mainSource]
                            )
                        }
                    }
                }
            }
        }
    }
}
