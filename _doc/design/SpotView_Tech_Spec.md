# SpotView 技术方案规范

> 本文档描述 SpotView V1.0 的完整技术方案，供 AI 开发者直接实现。  
> 所有决策均已确认，AI 必须严格按照本文档实现，不得自行决定技术方案。

---

## 目录

1. [技术栈与项目结构](#1-技术栈与项目结构)
2. [Core Data 数据模型](#2-core-data-数据模型)
3. [数据访问层 Repository](#3-数据访问层-repository)
4. [业务逻辑层 Service](#4-业务逻辑层-service)
5. [系统集成](#5-系统集成)
6. [UI 层 ViewModel](#6-ui-层-viewmodel)
7. [通知系统](#7-通知系统)
8. [代码常量](#8-代码常量)
9. [关键实现注意事项](#9-关键实现注意事项)

---

## 1. 技术栈与项目结构

### 1.1 技术栈

| 组件 | 技术选型 |
|------|----------|
| 开发语言 | Swift 5.9+ |
| UI 框架 | SwiftUI（AppKit 桥接） |
| 数据库 | Core Data |
| 最低系统 | macOS 13.0 |
| 架构模式 | MVVM |
| 文件监听 | FSEvents |
| 分发方式 | 直接分发 .dmg（需 Apple 公证） |

### 1.2 项目结构

```
SpotView/
├── App/
│   ├── SpotViewApp.swift          # @main 入口
│   ├── AppContainer.swift         # 依赖注入容器
│   └── AppDelegate.swift          # 应用生命周期
├── Models/
│   └── SpotView.xcdatamodeld      # Core Data 模型文件
├── Repositories/
│   ├── ImageSourceRepository.swift
│   ├── WallpaperImageRepository.swift
│   ├── CollectionRepository.swift
│   └── DisplaySettingRepository.swift
├── Services/
│   ├── ImageSourceService.swift
│   ├── WallpaperScheduler.swift
│   ├── ThumbnailService.swift
│   ├── FileMonitorService.swift
│   ├── SyncService.swift
│   └── LaunchAtLoginService.swift
├── ViewModels/
│   ├── PanelViewModel.swift
│   ├── DisplayCardViewModel.swift
│   ├── GalleryViewModel.swift
│   ├── GeneralViewModel.swift
│   ├── DisplaysViewModel.swift
│   ├── AdvancedViewModel.swift
│   └── ImageManagerViewModel.swift
├── Views/
│   ├── Panel/
│   ├── Settings/
│   └── ImageManager/
└── Utilities/
    ├── Constants.swift
    ├── Notifications.swift
    └── Extensions/
```

---

## 2. Core Data 数据模型

### 2.1 并发模型

**双 Context 架构：**

```swift
class PersistenceController {
    static let shared = PersistenceController()
    let container: NSPersistentContainer

    // 主 Context：UI 绑定，只在主线程操作
    var mainContext: NSManagedObjectContext {
        container.viewContext
    }

    // 后台 Context：所有写入操作，在后台线程操作
    func newBackgroundContext() -> NSManagedObjectContext {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return context
    }

    init() {
        container = NSPersistentContainer(name: "SpotView")
        // 轻量级迁移
        let options = [
            NSMigratePersistentStoresAutomaticallyOption: true,
            NSInferMappingModelAutomaticallyOption: true
        ]
        container.persistentStoreDescriptions.first?.setOption(
            options as NSDictionary,
            forKey: NSPersistentStoreFileProtectionKey
        )
        container.loadPersistentStores { _, error in
            if let error = error { fatalError("Core Data failed: \(error)") }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    func save() {
        guard mainContext.hasChanges else { return }
        try? mainContext.save()
    }
}
```

**规则：**
- 所有读取（UI 显示）：`mainContext`
- 所有写入（导入、更新、删除）：`backgroundContext`
- `automaticallyMergesChangesFromParent = true` 确保后台写入自动同步到主线程

### 2.2 实体定义

#### WallpaperImage

| 字段 | 类型 | 索引 | 默认值 | 说明 |
|------|------|:----:|--------|------|
| id | UUID | ✓ | 自动生成 | 主键 |
| url | URI | ✓ | — | 图片文件完整路径 |
| fileName | String | | — | 文件名 |
| fileSize | Int64 | | 0 | 文件大小（字节） |
| resolution | String? | | nil | 分辨率，如"1920x1080" |
| rating | Int16 | ✓ | 0 | 正=Like，负=Dislike，0=未评价 |
| isBlocked | Bool | ✓ | false | 是否屏蔽 |
| lastAccessDate | Date? | ✓ | nil | 上次设为壁纸的时间 |
| accessCount | Int32 | | 0 | 累计设为壁纸次数 |
| thumbnailPath | String? | | nil | 缩略图文件路径 |
| needsThumbnailGeneration | Bool | | true | 是否需要生成缩略图 |

**关系：**
- `source` → ImageSource（多对一，Delete Rule: Nullify）
- `collections` ↔ Collection（多对多，Delete Rule: Nullify）

#### ImageSource

| 字段 | 类型 | 索引 | 默认值 | 说明 |
|------|------|:----:|--------|------|
| id | UUID | ✓ | 自动生成 | 主键 |
| type | String | | "local" | "local" 或 "cloud"（V1.1预留） |
| name | String | | — | 显示名称 |
| path | URI? | | nil | 本地文件夹路径 |
| useAsCollection | Bool | | false | 是否自动创建 folder 集合 |

**注意：`isActive` 字段已移除，不得添加。**

**关系：**
- `images` → WallpaperImage（一对多，Delete Rule: Cascade）
- `derivedCollections` → Collection（一对多，Delete Rule: Cascade）

#### Collection

| 字段 | 类型 | 索引 | 默认值 | 说明 |
|------|------|:----:|--------|------|
| id | UUID | ✓ | 自动生成 | 主键 |
| topic | String | | "新建集合" | 集合名称 |
| preferenceLevel | Int16 | | 50 | 偏好程度（1-100） |
| createdAt | Date | | now | 创建时间 |
| sourceType | Int16 | | 0 | 0=manual，1=folder |
| color | String | | 自动分配 | 标识颜色名称 |
| managerSortOrder | Int16 | | 集合总数 | 图片管理器左列排序 |

**关系：**
- `sourceImageSource` → ImageSource（多对一，可为nil，Delete Rule: Nullify）
- `images` ↔ WallpaperImage（多对多，Delete Rule: Nullify）

#### DisplaySetting

| 字段 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| id | UUID | 自动生成 | 主键 |
| screenID | String | — | NSScreen 唯一标识符 |
| changeInterval | Double | 3600 | 切换间隔（秒） |

**注意：显示器断开连接后，DisplaySetting 记录保留，不删除。下次接入时自动复用。**

### 2.3 删除规则汇总

| 关系 | 删除规则 | 效果 |
|------|----------|------|
| ImageSource → WallpaperImage | Cascade | 删除图片源，图片记录自动删除 |
| ImageSource → Collection（folder） | Cascade | 删除图片源，派生集合自动删除 |
| Collection → WallpaperImage | Nullify | 删除集合，图片保留，关联解除 |
| WallpaperImage → Collection | Nullify | 删除图片，集合保留，关联解除 |
| WallpaperImage → ImageSource | Nullify | 图片记录保留，source 设为 nil |

### 2.4 缩略图文件命名规范

```swift
enum ThumbnailSize: String {
    case thumbnail = "thumbnail"  // 120×80px，列表视图
    case medium = "medium"        // 220×220px，Panel 和 Displays 页面
}

func thumbnailPath(for image: WallpaperImage, size: ThumbnailSize) -> URL {
    let cacheDir = FileManager.default.urls(
        for: .cachesDirectory,
        in: .userDomainMask
    ).first!
    return cacheDir
        .appendingPathComponent("SpotView/Thumbnails")
        .appendingPathComponent("\(image.id.uuidString)_\(size.rawValue).jpg")
}
```

---

## 3. 数据访问层 Repository

所有 Repository 采用**具体类实现**，不使用 Protocol。

### 3.1 ImageSourceRepository

```swift
class ImageSourceRepository {
    private let context: NSManagedObjectContext

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    func fetchAll() -> [ImageSource] {
        let request = ImageSource.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    func fetch(by id: UUID) -> ImageSource? {
        let request = ImageSource.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        return try? context.fetch(request).first
    }

    func add(path: URL, name: String) -> ImageSource {
        let source = ImageSource(context: context)
        source.id = UUID()
        source.type = "local"
        source.name = name
        source.path = path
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
        // 删除前先清理缩略图文件（Core Data Cascade 不处理磁盘文件）
        source.images.forEach { image in
            ThumbnailService.shared.deleteThumbnails(for: image)
        }
        context.delete(source)
        try? context.save()
    }
}
```

### 3.2 WallpaperImageRepository

```swift
class WallpaperImageRepository {
    private let context: NSManagedObjectContext

    func fetchAll(in source: ImageSource, offset: Int = 0, limit: Int = 0) -> [WallpaperImage] {
        let request = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "source == %@", source)
        request.sortDescriptors = [NSSortDescriptor(key: "fileName", ascending: true)]
        if limit > 0 {
            request.fetchOffset = offset
            request.fetchLimit = limit
        }
        return (try? context.fetch(request)) ?? []
    }

    func fetch(by url: URL) -> WallpaperImage? {
        let request = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "url == %@", url as CVarArg)
        return try? context.fetch(request).first
    }

    func fetchBlocked() -> [WallpaperImage] {
        let request = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "isBlocked == true")
        request.sortDescriptors = [NSSortDescriptor(key: "fileName", ascending: true)]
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
        ThumbnailService.shared.deleteThumbnails(for: image)
        context.delete(image)
        try? context.save()
    }
}
```

### 3.3 CollectionRepository

```swift
class CollectionRepository {
    private let context: NSManagedObjectContext

    // Gallery 页面：按创建时间倒序
    func fetchAll() -> [Collection] {
        let request = Collection.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        return (try? context.fetch(request)) ?? []
    }

    // 图片管理器左列：按 managerSortOrder
    func fetchAllForManager() -> [Collection] {
        let request = Collection.fetchRequest()
        request.predicate = NSPredicate(format: "sourceType == 0")  // 仅手动集合
        request.sortDescriptors = [NSSortDescriptor(key: "managerSortOrder", ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    func createManual(name: String) -> Collection {
        let collection = Collection(context: context)
        collection.id = UUID()
        collection.topic = name
        collection.preferenceLevel = 50
        collection.createdAt = Date()
        collection.sourceType = 0
        collection.managerSortOrder = Int16(fetchAll().count)  // 新集合排在管理器最后
        collection.color = autoAssignColor()
        try? context.save()
        return collection
    }

    func createFolder(for source: ImageSource) -> Collection {
        let collection = Collection(context: context)
        collection.id = UUID()
        collection.topic = source.name
        collection.preferenceLevel = 50
        collection.createdAt = Date()
        collection.sourceType = 1
        collection.sourceImageSource = source
        collection.managerSortOrder = Int16(fetchAll().count)
        collection.color = autoAssignColor()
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
        // 如果是 folder 集合，同步更新对应 ImageSource 的 useAsCollection
        if collection.sourceType == 1 {
            collection.sourceImageSource?.useAsCollection = false
        }
        context.delete(collection)
        try? context.save()
    }

    // 自动分配颜色：按创建顺序循环
    private func autoAssignColor() -> String {
        let colors = ["red", "orange", "yellow", "green", "mint", "teal",
                      "cyan", "blue", "indigo", "purple", "pink", "brown"]
        let count = fetchAll().count
        return colors[count % colors.count]
    }
}
```

### 3.4 DisplaySettingRepository

```swift
class DisplaySettingRepository {
    private let context: NSManagedObjectContext

    // upsert 语义：不存在则创建，存在则更新
    func setInterval(_ interval: TimeInterval, for screenID: String) {
        let request = DisplaySetting.fetchRequest()
        request.predicate = NSPredicate(format: "screenID == %@", screenID)

        if let existing = try? context.fetch(request).first {
            existing.changeInterval = interval
        } else {
            let setting = DisplaySetting(context: context)
            setting.id = UUID()
            setting.screenID = screenID
            setting.changeInterval = interval
        }
        try? context.save()
    }

    func fetch(for screenID: String) -> DisplaySetting? {
        let request = DisplaySetting.fetchRequest()
        request.predicate = NSPredicate(format: "screenID == %@", screenID)
        return try? context.fetch(request).first
    }
}
```

---

## 4. 业务逻辑层 Service

### 4.1 AppContainer（依赖注入容器）

```swift
class AppContainer: ObservableObject {
    // Repositories
    let imageSourceRepo: ImageSourceRepository
    let wallpaperImageRepo: WallpaperImageRepository
    let collectionRepo: CollectionRepository
    let displaySettingRepo: DisplaySettingRepository

    // Services
    let thumbnailService: ThumbnailService
    let imageSourceService: ImageSourceService
    let fileMonitorService: FileMonitorService
    let wallpaperScheduler: WallpaperScheduler
    let syncService: SyncService
    let launchAtLoginService: LaunchAtLoginService

    // 全局共享 ViewModels（Panel 和 Displays 页面共用）
    @Published var displayCardViewModels: [DisplayCardViewModel] = []

    init(context: NSManagedObjectContext) {
        // 按依赖顺序创建
        imageSourceRepo = ImageSourceRepository(context: context)
        wallpaperImageRepo = WallpaperImageRepository(context: context)
        collectionRepo = CollectionRepository(context: context)
        displaySettingRepo = DisplaySettingRepository(context: context)

        thumbnailService = ThumbnailService(wallpaperImageRepo: wallpaperImageRepo)

        imageSourceService = ImageSourceService(
            imageSourceRepo: imageSourceRepo,
            wallpaperImageRepo: wallpaperImageRepo,
            thumbnailService: thumbnailService
        )

        fileMonitorService = FileMonitorService(
            imageSourceService: imageSourceService
        )

        wallpaperScheduler = WallpaperScheduler(
            collectionRepo: collectionRepo,
            wallpaperImageRepo: wallpaperImageRepo,
            displaySettingRepo: displaySettingRepo
        )

        syncService = SyncService(
            imageSourceService: imageSourceService,
            imageSourceRepo: imageSourceRepo
        )

        launchAtLoginService = LaunchAtLoginService()

        // 初始化全局共享 DisplayCardViewModels
        displayCardViewModels = NSScreen.screens.map {
            DisplayCardViewModel(screen: $0, container: self)
        }
    }

    func start() {
        fileMonitorService.startMonitoring()
        wallpaperScheduler.start()
        // 读取用户设置的同步间隔
        let interval = UserDefaults.standard.double(forKey: "syncInterval")
        syncService.start(interval: interval > 0 ? interval : 86400)

        // 监听热插拔
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screensDidChange() {
        let currentScreens = Set(NSScreen.screens.map { $0.screenID })
        let existingScreens = Set(displayCardViewModels.map { $0.screen.screenID })

        // 新接入：添加
        NSScreen.screens
            .filter { !existingScreens.contains($0.screenID) }
            .forEach { screen in
                displayCardViewModels.append(
                    DisplayCardViewModel(screen: screen, container: self)
                )
            }

        // 断开：移除
        displayCardViewModels.removeAll {
            !currentScreens.contains($0.screen.screenID)
        }

        // 按物理位置排序
        displayCardViewModels.sort { $0.screen.frame.minX < $1.screen.frame.minX }
    }
}
```

### 4.2 ImageSourceService

```swift
class ImageSourceService {
    private let imageSourceRepo: ImageSourceRepository
    private let wallpaperImageRepo: WallpaperImageRepository
    private let thumbnailService: ThumbnailService

    // 添加图片源：创建记录 + 触发异步全量扫描
    func addImageSource(path: URL) async {
        let name = path.lastPathComponent
        let source = imageSourceRepo.add(path: path, name: name)

        await MainActor.run {
            NotificationCenter.default.post(
                name: .imageSourceScanCompleted,
                object: nil,
                userInfo: ["imageSource": source]
            )
        }

        await fullScan(source: source)
    }

    // 全量扫描（首次添加、手动刷新）
    func fullScan(source: ImageSource) async {
        guard let path = source.path else { return }

        let supportedExtensions = ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"]
        let diskURLs = Set(
            (try? FileManager.default.contentsOfDirectory(
                at: path,
                includingPropertiesForKeys: nil
            ))?
            .filter { supportedExtensions.contains($0.pathExtension.lowercased()) }
            ?? []
        )

        let dbURLs = Set(source.images.compactMap { $0.url })
        let toAdd = diskURLs.subtracting(dbURLs)
        let toDelete = dbURLs.subtracting(diskURLs)

        // 分批写入，每批100张
        let addBatches = Array(toAdd).chunked(into: 100)
        for batch in addBatches {
            await withCheckedContinuation { continuation in
                Task(priority: .background) {
                    batch.forEach { url in
                        _ = self.wallpaperImageRepo.add(url: url, in: source)
                    }
                    continuation.resume()
                }
            }
        }

        toDelete.forEach { url in
            if let image = wallpaperImageRepo.fetch(by: url) {
                wallpaperImageRepo.delete(image)
            }
        }

        await MainActor.run {
            NotificationCenter.default.post(
                name: .imageSourceScanCompleted,
                object: nil,
                userInfo: ["imageSource": source]
            )
        }

        // 触发缩略图生成
        let newImages = toAdd.compactMap { wallpaperImageRepo.fetch(by: $0) }
        await thumbnailService.generateThumbnails(for: newImages)
    }

    // FSEvents 增量更新：只处理具体变化的文件
    func handleFileAdded(url: URL, in source: ImageSource) async {
        let supportedExtensions = ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"]
        guard supportedExtensions.contains(url.pathExtension.lowercased()) else { return }
        guard wallpaperImageRepo.fetch(by: url) == nil else { return }  // 去重

        let image = wallpaperImageRepo.add(url: url, in: source)

        await MainActor.run {
            NotificationCenter.default.post(name: .imageSourceDidUpdate, object: nil,
                userInfo: ["imageSource": source])
        }

        await thumbnailService.generateThumbnailUrgent(for: image)
    }

    func handleFileRemoved(url: URL, in source: ImageSource) async {
        guard let image = wallpaperImageRepo.fetch(by: url) else { return }
        wallpaperImageRepo.delete(image)

        await MainActor.run {
            NotificationCenter.default.post(name: .imageSourceDidUpdate, object: nil,
                userInfo: ["imageSource": source])
        }
    }

    func deleteImageSource(_ source: ImageSource) async {
        imageSourceRepo.delete(source)
    }
}
```

### 4.3 FileMonitorService

```swift
class FileMonitorService {
    private let imageSourceService: ImageSourceService
    private var eventStreams: [UUID: FSEventStreamRef] = [:]
    private var debounceTimers: [UUID: Timer] = [:]

    func startMonitoring() {
        imageSourceService.imageSourceRepo.fetchAll().forEach { addMonitor(for: $0) }
    }

    func stopMonitoring() {
        eventStreams.values.forEach { FSEventStreamStop($0); FSEventStreamInvalidate($0) }
        eventStreams.removeAll()
    }

    func addMonitor(for source: ImageSource) {
        guard let path = source.path?.path else { return }

        // FSEvents 回调，携带具体文件路径和事件类型
        let callback: FSEventStreamCallback = { _, clientCallBackInfo, numEvents, eventPaths, eventFlags, _ in
            // 处理具体文件级别事件
        }

        var context = FSEventStreamContext(version: 0, info: nil, retain: nil, release: nil, copyDescription: nil)
        let stream = FSEventStreamCreate(
            nil, callback, &context,
            [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            2.0,  // 2秒防抖：2秒内的事件合并为一次回调
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents)
        )!

        FSEventStreamSchedule(stream, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        FSEventStreamStart(stream)
        eventStreams[source.id] = stream
    }

    func removeMonitor(for source: ImageSource) {
        guard let stream = eventStreams[source.id] else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        eventStreams.removeValue(forKey: source.id)
    }
}
```

### 4.4 SyncService（定期全量扫描）

```swift
class SyncService {
    private let imageSourceService: ImageSourceService
    private let imageSourceRepo: ImageSourceRepository
    private var syncTimer: Timer?
    private var isSyncing = false  // 互斥标志

    func start(interval: TimeInterval) {
        syncTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            Task(priority: .background) {
                await self.startFullSync()
            }
        }
    }

    func stop() {
        syncTimer?.invalidate()
        syncTimer = nil
    }

    func startFullSync() async {
        // 互斥：前一次扫描未完成则直接退出
        guard !isSyncing else {
            print("[SyncService] Sync already in progress, skipping.")
            return
        }

        isSyncing = true
        defer { isSyncing = false }  // 无论正常结束还是异常，都重置标志

        for source in imageSourceRepo.fetchAll() {
            await imageSourceService.fullScan(source: source)
        }
    }
}
```

### 4.5 ThumbnailService

```swift
class ThumbnailService {
    static let shared = ThumbnailService(wallpaperImageRepo: ...)

    // 高优先级队列（用户正在看）
    private let highPriorityQueue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 2
        q.qualityOfService = .userInitiated
        return q
    }()

    // 低优先级队列（后台批量）
    private let lowPriorityQueue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 1
        q.qualityOfService = .background
        return q
    }()

    // UI 需要时立即生成（高优先级）
    func generateThumbnailUrgent(for image: WallpaperImage) async {
        // 从低优先级队列取消该任务（如果存在）
        // 加入高优先级队列
    }

    // 批量后台生成（低优先级）
    func generateThumbnails(for images: [WallpaperImage]) async {
        images.forEach { image in
            lowPriorityQueue.addOperation {
                self.generateThumbnail(for: image, size: .medium)
                self.generateThumbnail(for: image, size: .thumbnail)
            }
        }
    }

    // 删除缩略图文件
    func deleteThumbnails(for image: WallpaperImage) {
        [ThumbnailSize.thumbnail, .medium].forEach { size in
            let path = thumbnailPath(for: image, size: size)
            try? FileManager.default.removeItem(at: path)
        }
    }

    private func generateThumbnail(for image: WallpaperImage, size: ThumbnailSize) {
        guard let url = image.url else { return }
        let targetSize: CGSize = size == .medium
            ? CGSize(width: 220, height: 220)
            : CGSize(width: 120, height: 80)
        // 读取原图 → 生成缩略图 → 保存到缓存目录
    }
}
```

### 4.6 WallpaperScheduler

```swift
class WallpaperScheduler {
    private let collectionRepo: CollectionRepository
    private let wallpaperImageRepo: WallpaperImageRepository
    private let displaySettingRepo: DisplaySettingRepository
    private var timers: [String: Timer] = [:]  // key = screenID

    func start() {
        NSScreen.screens.forEach { startTimer(for: $0) }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func stop() {
        timers.values.forEach { $0.invalidate() }
        timers.removeAll()
    }

    // 用户点击🔄，立即切换
    func refreshWallpaper(for screen: NSScreen) {
        scheduleNext(for: screen)
        // 重置该显示器的 Timer
        startTimer(for: screen)
    }

    private func startTimer(for screen: NSScreen) {
        let screenID = screen.screenID
        timers[screenID]?.invalidate()

        let setting = displaySettingRepo.fetch(for: screenID)
        let interval = setting?.changeInterval ?? 3600

        timers[screenID] = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            self.scheduleNext(for: screen)
        }
    }

    private func scheduleNext(for screen: NSScreen) {
        guard let collection = selectCollection() else {
            // 所有图片均被屏蔽
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .allImagesBlocked, object: nil)
            }
            return
        }

        guard let image = selectImage(from: collection) else { return }

        // 设置壁纸
        let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
            .allowClipping: true
        ]
        try? NSWorkspace.shared.setDesktopImageURL(image.url!, for: screen, options: options)

        // 更新访问记录
        wallpaperImageRepo.updateLastAccess(image)

        // 发通知（主线程）
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .wallpaperDidChange,
                object: nil,
                userInfo: ["screen": screen, "wallpaperImage": image]
            )
        }
    }

    private func selectCollection() -> Collection? {
        let collections = collectionRepo.fetchAll()
            .filter { !$0.images.filter { !$0.isBlocked }.isEmpty }
        guard !collections.isEmpty else { return nil }

        let total = collections.reduce(0) { $0 + Int($1.preferenceLevel) }
        var random = Int.random(in: 0..<total)
        for c in collections {
            random -= Int(c.preferenceLevel)
            if random < 0 { return c }
        }
        return collections.last
    }

    private func selectImage(from collection: Collection) -> WallpaperImage? {
        let images = collection.images.filter { !$0.isBlocked }
        guard !images.isEmpty else { return nil }

        let weights = images.map { imageWeight(for: $0) }
        let total = weights.reduce(0, +)
        var random = Double.random(in: 0..<total)
        for (image, weight) in zip(images, weights) {
            random -= weight
            if random < 0 { return image }
        }
        return images.last
    }

    private func imageWeight(for image: WallpaperImage) -> Double {
        var weight = 50.0 + Double(image.rating)

        if let lastAccess = image.lastAccessDate {
            let hours = Date().timeIntervalSince(lastAccess) / 3600
            let decayHours = UserDefaults.standard.double(forKey: "decayInterval") / 3600
            if hours < decayHours {
                weight *= 0.5  // recentAccessPenalty
            }
        }

        if image.accessCount > 10 {
            weight *= 0.67  // accessFrequencyPenalty
        }

        return max(weight, 1.0)  // minimumImageWeight
    }

    @objc private func screensDidChange() {
        let currentScreenIDs = Set(NSScreen.screens.map { $0.screenID })
        let existingIDs = Set(timers.keys)

        // 新接入：启动新 Timer
        NSScreen.screens
            .filter { !existingIDs.contains($0.screenID) }
            .forEach { startTimer(for: $0) }

        // 断开：停止 Timer
        existingIDs.subtracting(currentScreenIDs).forEach { id in
            timers[id]?.invalidate()
            timers.removeValue(forKey: id)
        }
    }
}
```

### 4.7 LaunchAtLoginService

```swift
import ServiceManagement

class LaunchAtLoginService {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func enable() {
        try? SMAppService.mainApp.register()
    }

    func disable() {
        try? SMAppService.mainApp.unregister()
    }
}
```

---

## 5. 系统集成

### 5.1 应用入口

```swift
@main
struct SpotViewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    let container: AppContainer

    init() {
        container = AppContainer(context: PersistenceController.shared.mainContext)
        container.start()
    }

    var body: some Scene {
        MenuBarExtra("SpotView", systemImage: "photo.on.rectangle") {
            PanelView()
                .environmentObject(container)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(container)
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillTerminate(_ notification: Notification) {
        // 退出时只需确保 Core Data 数据不丢失
        PersistenceController.shared.save()
    }
}
```

### 5.2 通知定义（完整列表）

见第7节。

---

## 6. UI 层 ViewModel

### 6.1 DisplayCardViewModel（全局共享）

```swift
class DisplayCardViewModel: ObservableObject {
    let screen: NSScreen
    @Published var currentWallpaper: WallpaperImage?
    @Published var thumbnailImage: NSImage?
    @Published var isLiked: Bool = false
    @Published var isDisliked: Bool = false
    @Published var isBlocked: Bool = false
    @Published var showBlockAlert: Bool = false

    private let container: AppContainer

    init(screen: NSScreen, container: AppContainer) {
        self.screen = screen
        self.container = container

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(wallpaperDidChange(_:)),
            name: .wallpaperDidChange,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc func wallpaperDidChange(_ notification: Notification) {
        guard
            let notifScreen = notification.userInfo?["screen"] as? NSScreen,
            notifScreen == screen,
            let image = notification.userInfo?["wallpaperImage"] as? WallpaperImage
        else { return }

        DispatchQueue.main.async {
            self.updateWallpaper(image)
        }
    }

    func updateWallpaper(_ image: WallpaperImage) {
        currentWallpaper = image
        isLiked = image.rating > 0
        isDisliked = image.rating < 0
        isBlocked = image.isBlocked
        loadThumbnail(for: image)
    }

    func refresh() {
        container.wallpaperScheduler.refreshWallpaper(for: screen)
    }

    func like() {
        guard let image = currentWallpaper else { return }
        let newRating: Int16 = image.rating > 0 ? 0 : 50
        container.wallpaperImageRepo.updateRating(image, rating: newRating)
        isLiked = newRating > 0
        isDisliked = false
    }

    func dislike() {
        guard let image = currentWallpaper else { return }
        let newRating: Int16 = image.rating < 0 ? 0 : -50
        container.wallpaperImageRepo.updateRating(image, rating: newRating)
        isDisliked = newRating < 0
        isLiked = false
    }

    func requestBlock() {
        showBlockAlert = true  // 不关闭 Popover，直接弹 Alert
    }

    func confirmBlock() {
        guard let image = currentWallpaper else { return }
        container.wallpaperImageRepo.setBlocked(image, blocked: true)
        showBlockAlert = false
    }

    private func loadThumbnail(for image: WallpaperImage) {
        Task(priority: .userInitiated) {
            if let path = image.thumbnailPath,
               let nsImage = NSImage(contentsOfFile: path) {
                await MainActor.run { self.thumbnailImage = nsImage }
            } else {
                // 缩略图不存在，触发生成
                await container.thumbnailService.generateThumbnailUrgent(for: image)
            }
        }
    }
}
```

### 6.2 PanelViewModel

```swift
class PanelViewModel: ObservableObject {
    @Published var isExpanded: Bool = false  // 面板级别，不持久化

    // 直接使用 AppContainer 中的全局共享 displayCardViewModels
    // 不在 PanelViewModel 中单独维护
}
```

### 6.3 GalleryViewModel（NSFetchedResultsController）

```swift
class GalleryViewModel: ObservableObject, NSFetchedResultsControllerDelegate {
    @Published var imageSources: [ImageSource] = []
    @Published var collections: [Collection] = []
    @Published var blockedImages: [WallpaperImage] = []
    @Published var allSelectState: AllSelectState = .none

    enum AllSelectState { case all, partial, none }

    // 3个 FRC，分别监听3种实体变化
    private lazy var imageSourceFRC: NSFetchedResultsController<ImageSource> = {
        let request = ImageSource.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "name", ascending: true)]
        let frc = NSFetchedResultsController(
            fetchRequest: request,
            managedObjectContext: PersistenceController.shared.mainContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        frc.delegate = self
        return frc
    }()

    private lazy var collectionFRC: NSFetchedResultsController<Collection> = {
        let request = Collection.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        let frc = NSFetchedResultsController(
            fetchRequest: request,
            managedObjectContext: PersistenceController.shared.mainContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        frc.delegate = self
        return frc
    }()

    private lazy var blockedFRC: NSFetchedResultsController<WallpaperImage> = {
        let request = WallpaperImage.fetchRequest()
        request.predicate = NSPredicate(format: "isBlocked == true")
        request.sortDescriptors = [NSSortDescriptor(key: "fileName", ascending: true)]
        let frc = NSFetchedResultsController(
            fetchRequest: request,
            managedObjectContext: PersistenceController.shared.mainContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        frc.delegate = self
        return frc
    }()

    init() {
        try? imageSourceFRC.performFetch()
        try? collectionFRC.performFetch()
        try? blockedFRC.performFetch()
        updatePublished()
    }

    // 任意 FRC 数据变化时自动回调
    func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        updatePublished()
    }

    private func updatePublished() {
        imageSources = imageSourceFRC.fetchedObjects ?? []
        collections = collectionFRC.fetchedObjects ?? []
        blockedImages = blockedFRC.fetchedObjects ?? []
        updateAllSelectState()
    }

    private func updateAllSelectState() {
        let total = imageSources.count
        let selected = imageSources.filter { $0.useAsCollection }.count
        if selected == 0 { allSelectState = .none }
        else if selected == total { allSelectState = .all }
        else { allSelectState = .partial }
    }
}
```

### 6.4 GeneralViewModel

```swift
class GeneralViewModel: ObservableObject {
    @AppStorage("syncInterval") var syncInterval: Double = 86400
    @Published var cacheSize: String = ""
    @Published var isCalculatingCache: Bool = false

    var launchAtLogin: Bool {
        get { launchAtLoginService.isEnabled }
        set { newValue ? launchAtLoginService.enable() : launchAtLoginService.disable() }
    }

    @AppStorage("language") var language: String = "system"
    @AppStorage("colorScheme") var colorScheme: String = "system"

    func calculateCacheSize() {
        isCalculatingCache = true
        Task(priority: .background) {
            let cacheDir = FileManager.default.urls(
                for: .cachesDirectory, in: .userDomainMask
            ).first!.appendingPathComponent("SpotView/Thumbnails")

            var totalSize: Int64 = 0
            var count = 0
            if let enumerator = FileManager.default.enumerator(at: cacheDir,
                includingPropertiesForKeys: [.fileSizeKey]) {
                for case let url as URL in enumerator {
                    totalSize += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                    count += 1
                }
            }

            let formatted = ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
            await MainActor.run {
                self.cacheSize = "\(formatted) · \(count) 张缩略图"
                self.isCalculatingCache = false
            }
        }
    }

    func clearCache() {
        let cacheDir = FileManager.default.urls(
            for: .cachesDirectory, in: .userDomainMask
        ).first!.appendingPathComponent("SpotView/Thumbnails")
        try? FileManager.default.removeItem(at: cacheDir)
        calculateCacheSize()
    }
}
```

### 6.5 AdvancedViewModel

```swift
class AdvancedViewModel: ObservableObject {
    @AppStorage("collectionWeightRatio") var collectionWeightRatio: Double = 0.7
    @AppStorage("decayInterval") var decayInterval: Double = 86400  // 24小时（秒）

    var imageWeightRatio: Double { 1.0 - collectionWeightRatio }  // 自动计算，永远与 collectionWeightRatio 互补

    func resetToDefaults() {
        collectionWeightRatio = 0.7
        decayInterval = 86400
    }
}
```

### 6.6 ImageManagerViewModel

```swift
class ImageManagerViewModel: ObservableObject {
    // 左列
    @Published var collections: [Collection] = []

    // 中列
    @Published var images: [WallpaperImage] = []
    @Published var selectedImages: Set<NSManagedObjectID> = []
    @Published var viewMode: ViewMode = .grid
    private var currentPage = 0
    private let pageSize = 200

    // 右列
    @Published var imageSources: [ImageSource] = []
    @Published var selectedImageSource: ImageSource?

    enum ViewMode { case list, grid, gallery }

    // 切换图片源：加载第一页
    func selectImageSource(_ source: ImageSource) {
        selectedImageSource = source
        currentPage = 0
        images = container.wallpaperImageRepo.fetchAll(
            in: source, offset: 0, limit: pageSize
        )
    }

    // 滚动到底部时加载下一页
    func loadNextPageIfNeeded(currentImage: WallpaperImage) {
        guard let index = images.firstIndex(of: currentImage),
              index > images.count - 20,
              let source = selectedImageSource else { return }
        currentPage += 1
        let nextBatch = container.wallpaperImageRepo.fetchAll(
            in: source, offset: currentPage * pageSize, limit: pageSize
        )
        images.append(contentsOf: nextBatch)
    }

    // 快捷键 1-9：toggle 集合关联
    func toggleCollection(at index: Int) {
        guard index < collections.count else { return }
        let collection = collections[index]
        let selectedWallpapers = images.filter { selectedImages.contains($0.objectID) }

        selectedWallpapers.forEach { image in
            if collection.images.contains(image) {
                container.collectionRepo.removeImage(image, from: collection)
            } else {
                container.collectionRepo.addImage(image, to: collection)
            }
        }
    }

    // 拖拽排序后更新 managerSortOrder
    func updateCollectionOrder(_ reorderedCollections: [Collection]) {
        container.collectionRepo.updateManagerSortOrder(reorderedCollections)
        collections = reorderedCollections
    }
}
```

---

## 7. 通知系统

```swift
extension Notification.Name {
    // 壁纸切换完成
    // userInfo: ["screen": NSScreen, "wallpaperImage": WallpaperImage]
    // 发送方：WallpaperScheduler（主线程）
    // 接收方：DisplayCardViewModel、PanelViewModel
    static let wallpaperDidChange = Notification.Name("wallpaperDidChange")

    // 所有图片均被屏蔽，无法调度
    // userInfo: nil
    // 发送方：WallpaperScheduler（主线程）
    // 接收方：菜单栏图标
    static let allImagesBlocked = Notification.Name("allImagesBlocked")

    // 图片源扫描完成（首次添加或全量扫描完成）
    // userInfo: ["imageSource": ImageSource]
    // 发送方：ImageSourceService（主线程）
    // 接收方：GalleryViewModel（通过 FRC 自动响应，此通知用于更新图片数量显示）
    static let imageSourceScanCompleted = Notification.Name("imageSourceScanCompleted")

    // 图片源内容变化（FSEvents 增量更新）
    // userInfo: ["imageSource": ImageSource]
    // 发送方：ImageSourceService（主线程）
    // 接收方：GalleryViewModel（通过 FRC 自动响应）
    static let imageSourceDidUpdate = Notification.Name("imageSourceDidUpdate")

    // 图片源路径丢失（文件夹被移动或重命名）
    // userInfo: ["imageSource": ImageSource]
    // 发送方：FileMonitorService（主线程）
    // 接收方：GalleryViewModel（V1.1 处理，V1.0 预留定义）
    static let imageSourcePathLost = Notification.Name("imageSourcePathLost")
}

// 规则：所有通知必须在主线程发送
// 接收方不需要自己处理线程切换
```

---

## 8. 代码常量

```swift
struct Constants {
    // Panel
    static let popoverWidth: CGFloat = 380
    static let buttonAreaWidth: CGFloat = 30
    static let buttonSpacing: CGFloat = 12

    // 缩略图容器（Panel）
    static let thumbnailContainerSize: CGFloat = 220
    static let thumbnailBorderThickness: CGFloat = 3
    static let thumbnailAspectRatioMin: CGFloat = 0.5
    static let thumbnailAspectRatioMax: CGFloat = 2.0

    // 缩略图容器（Displays 页面）
    static let displaysAvatarSize: CGFloat = 80

    // 集合
    static let maxCollections: Int = 32
    static let defaultCollectionPreference: Int16 = 50

    // 评分
    static let defaultLikeRating: Int16 = 50
    static let defaultDislikeRating: Int16 = -50

    // 调度参数
    static let recentAccessPenalty: Double = 0.5
    static let accessCountThreshold: Int32 = 10
    static let accessFrequencyPenalty: Double = 0.67
    static let minimumImageWeight: Double = 1.0
    static let defaultCollectionWeightRatio: Double = 0.7
    static let defaultDecayInterval: TimeInterval = 86400  // 24小时

    // 默认调度间隔
    static let defaultSchedulingInterval: TimeInterval = 3600

    // 分批处理
    static let importBatchSize: Int = 100
    static let imageManagerPageSize: Int = 200

    // Settings 窗口
    static let settingsWindowWidth: CGFloat = 700
    static let settingsWindowHeight: CGFloat = 500
    static let settingsWindowMinWidth: CGFloat = 600
    static let settingsWindowMinHeight: CGFloat = 400

    // 图片管理器窗口
    static let imageManagerWindowWidth: CGFloat = 1100
    static let imageManagerWindowHeight: CGFloat = 700
    static let imageManagerMinWidth: CGFloat = 900
    static let imageManagerMinHeight: CGFloat = 600
    static let imageManagerLeftColumnWidth: CGFloat = 160
    static let imageManagerRightColumnWidth: CGFloat = 160

    // 支持的图片文件类型（硬编码，不在 UI 暴露）
    static let supportedImageExtensions = ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"]

    // 集合颜色池（12种，按创建顺序循环分配）
    static let collectionColors = ["red", "orange", "yellow", "green", "mint", "teal",
                                   "cyan", "blue", "indigo", "purple", "pink", "brown"]

    // 同步间隔默认值
    static let defaultSyncInterval: TimeInterval = 86400  // 每天

    // Settings 标题栏高度
    static let settingsTitleBarHeight: CGFloat = 52
}
```

---

## 9. 关键实现注意事项

### ⚠️ 1. isActive 字段已移除

`ImageSource` 实体**没有** `isActive` 字段，不得添加。图片源是否参与调度由关联的 Collection 决定。

### ⚠️ 2. 删除 folder 集合必须同步更新 ImageSource

```swift
// ✅ 正确
func delete(_ collection: Collection) {
    if collection.sourceType == 1 {
        collection.sourceImageSource?.useAsCollection = false  // 必须同步
    }
    context.delete(collection)
    try? context.save()
}

// ❌ 错误：只删除集合，图片源的 toggle 状态不更新
```

### ⚠️ 3. 🚫 屏蔽操作不关闭 Popover

```swift
// ✅ 正确：showBlockAlert = true，Popover 保持打开
func requestBlock() { showBlockAlert = true }

// ❌ 错误：关闭 Popover 再弹 Alert，体验极差
```

### ⚠️ 4. 所有通知必须在主线程发送

```swift
// ✅ 正确
await MainActor.run {
    NotificationCenter.default.post(name: .wallpaperDidChange, ...)
}

// ❌ 错误：在后台线程直接发送通知
```

### ⚠️ 5. GalleryViewModel 需要 3 个 FRC

```swift
// ✅ 正确：3个 FRC 分别监听
private var imageSourceFRC: NSFetchedResultsController<ImageSource>
private var collectionFRC: NSFetchedResultsController<Collection>
private var blockedFRC: NSFetchedResultsController<WallpaperImage>

// ❌ 错误：只创建一个 FRC，无法监听所有变化
```

### ⚠️ 6. DisplayCardViewModel 必须在 deinit 移除通知监听

```swift
deinit {
    NotificationCenter.default.removeObserver(self)  // 必须，防止内存泄露
}
```

### ⚠️ 7. SyncService 互斥标志

```swift
// ✅ 正确：isSyncing 标志防止重复扫描
guard !isSyncing else { return }
isSyncing = true
defer { isSyncing = false }  // defer 确保异常时也能重置

// ❌ 错误：没有互斥，前一次扫描未完成就开始新扫描
```

### ⚠️ 8. AdvancedViewModel 的 imageWeightRatio 自动计算

```swift
// ✅ 正确：computed property，永远与 collectionWeightRatio 互补
var imageWeightRatio: Double { 1.0 - collectionWeightRatio }

// ❌ 错误：两个独立的 @AppStorage，可能出现加起来不等于1的情况
```

### ⚠️ 9. 图片管理器分页加载

所有涉及加载实际图片文件内容的场景均需分页：

| 场景 | 策略 |
|------|------|
| 图片管理器中列 | 每页200张，滚动触发加载 |
| 缩略图生成 | 每批100张，后台队列 |
| Gallery 视图胶片条 | 按需加载可见区域 |

### ⚠️ 10. Settings 标题栏高度

在 detail 区域顶部手动渲染标题，不依赖 NSWindow 桥接：

```swift
VStack(spacing: 0) {
    Text(selectedPage.title)
        .font(.system(size: 17, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Constants.settingsTitleBarHeight)  // 52px
        .padding(.horizontal, 20)
    Divider()
    selectedPage.view
}
```

---

*本文档描述 SpotView V1.0 技术方案*  
*版本：v1.0 · 更新：2026-03-11*


### ⚠️ 11. 国际化实现规范

**文件结构：**
```
en.lproj/Localizable.strings
zh-Hans.lproj/Localizable.strings
```

**Xcode 项目配置：**
- Project → Info → Localizations 添加 English 和 Chinese Simplified
- 所有 UI 字符串使用 `NSLocalizedString` 或 SwiftUI `Text` 的本地化支持

**启动时强制语言（必须在 app 最早期执行）：**

```swift
// AppDelegate.swift — execute BEFORE any UI is initialized
static func applyLanguageSetting() {
    guard let savedLanguage = UserDefaults.standard.string(forKey: "language"),
          savedLanguage != "system" else {
        // "system": do not override, let OS decide
        return
    }
    UserDefaults.standard.set([savedLanguage], forKey: "AppleLanguages")
    UserDefaults.standard.synchronize()
}
```

调用时机：
```swift
// AppDelegate.swift
func applicationWillFinishLaunching(_ notification: Notification) {
    AppDelegate.applyLanguageSetting()  // must be before any window/view creation
}
```

**General 页面语言切换行为：**
```swift
// After saving language selection to UserDefaults:
// Show inline hint text below the Language Picker
// Do NOT show an Alert, do NOT provide a restart button

if language != "system" {
    Text("Language change will take effect after restarting SpotView.")
        .font(.system(size: 11))
        .foregroundColor(.secondary)
}
```

**跟随系统：**
- 不写入 `AppleLanguages`
- 系统语言无匹配时自动 fallback 到 English

**注意：**
- 语言切换不实时生效，必须重启
- `applyLanguageSetting()` 必须在任何 UI 初始化之前调用
- 若在 UI 初始化后才调用，语言不会切换
