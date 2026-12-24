# SpotView V1.0 AI 开发提示词

> 每个任务对应一个独立提示词，按编号顺序执行。
> 所有代码注释必须使用英文。

---

## T01 · 项目初始化

```
You are an expert macOS developer using Swift and SwiftUI. Your task is to implement T01: Project Initialization for a macOS menu bar app called SpotView.

## Project Overview
SpotView is a macOS wallpaper management app that runs as a menu bar agent (no Dock icon). It manages wallpaper collections and automatically switches wallpapers on a schedule.

## Prerequisites — Create Xcode Project Manually First
Before implementing this task, the Xcode project must already exist.
Create it manually in Xcode:
1. File → New → Project → macOS → App
2. Product Name: SpotView
3. Interface: SwiftUI
4. Language: Swift
5. Include Core Data: YES
6. Save to your preferred directory

This task adds and modifies files inside that existing project.

## Requirements

### App Configuration
- Minimum deployment target: macOS 13.0
- App runs as agent mode: LSUIElement = YES in Info.plist (no Dock icon)
- Menu bar icon: SF Symbol "photo.tv"
- MenuBarExtra style: .window

### File Structure to Create
SpotView/
├── App/
│   ├── SpotViewApp.swift
│   ├── AppDelegate.swift
│   └── AppContainer.swift
├── Persistence/
│   └── PersistenceController.swift
└── Utilities/
    └── (empty folder placeholder)

### SpotViewApp.swift
- Entry point (@main)
- MenuBarExtra with SF Symbol "photo.on.rectangle", style: .window
- Placeholder Text("SpotView Panel") for panel — replaced in T12
- Placeholder Text("Settings") for settings — replaced in T11
- NSApplicationDelegateAdaptor for AppDelegate
- Inject AppContainer via .environmentObject

### AppDelegate.swift
- applicationWillFinishLaunching: apply language setting BEFORE any UI is created
  ```swift
  static func applyLanguageSetting() {
      guard let lang = UserDefaults.standard.string(forKey: "language"),
            lang != "system" else { return }
      UserDefaults.standard.set([lang], forKey: "AppleLanguages")
      UserDefaults.standard.synchronize()
  }
  ```
- applicationWillTerminate: call PersistenceController.shared.save()
- No other logic needed in V1.0

### AppContainer.swift
- Empty skeleton, fully implemented in T19
- Must be ObservableObject
- Declare all service/repository properties as commented placeholders

### PersistenceController.swift
- Singleton: static let shared
- NSPersistentContainer named "SpotView"
- mainContext: container.viewContext (main thread, for reading)
- newBackgroundContext(): new background context for write operations
- automaticallyMergesChangesFromParent = true on mainContext
- Lightweight migration: NSMigratePersistentStoresAutomaticallyOption and NSInferMappingModelAutomaticallyOption both true
- save(): only saves if mainContext.hasChanges

## Code Style
- All comments must be in English
- async/await for concurrency
- No force unwraps except fatalError on Core Data load failure

## Acceptance Criteria
- App compiles without errors or warnings
- Menu bar icon appears on launch, no Dock icon
- Clicking icon shows placeholder text
- Core Data stack initializes without crashing
```

---

## T02 · Core Data 模型

```
You are an expert macOS developer. Your task is to implement T02: Core Data Model for SpotView.

## Prerequisites
- T01 is complete. PersistenceController.swift exists with NSPersistentContainer named "SpotView".

## Task
Create the Core Data model file: SpotView.xcdatamodeld

Define exactly 4 entities as specified below. Do not add any extra fields or relationships.

---

## Entity 1: WallpaperImage

Attributes:
- id: UUID, indexed
- url: URI, indexed
- fileName: String
- fileSize: Int64, default 0
- resolution: String, optional
- rating: Int16, indexed, default 0
- isBlocked: Boolean, indexed, default false
- lastAccessDate: Date, indexed, optional
- accessCount: Int32, default 0
- thumbnailPath: String, optional
- needsThumbnailGeneration: Boolean, default true

Relationships:
- source → ImageSource (to-one, optional, delete rule: Nullify)
- collections ↔ Collection (to-many, delete rule: Nullify) [inverse of Collection.images]

---

## Entity 2: ImageSource

Attributes:
- id: UUID, indexed
- type: String, default "local"
- name: String
- path: URI, optional
- useAsCollection: Boolean, default false

IMPORTANT: Do NOT add isActive field. It has been removed from the data model.

Relationships:
- images → WallpaperImage (to-many, delete rule: Cascade) [inverse of WallpaperImage.source]
- derivedCollections → Collection (to-many, delete rule: Cascade) [inverse of Collection.sourceImageSource]

---

## Entity 3: Collection

Attributes:
- id: UUID, indexed
- topic: String, default "New Collection"
- preferenceLevel: Int16, default 50
- createdAt: Date
- sourceType: Int16, default 0  // 0 = manual, 1 = folder
- color: String
- managerSortOrder: Int16, default 0  // sort order in image manager left column

Relationships:
- sourceImageSource → ImageSource (to-one, optional, delete rule: Nullify) [inverse of ImageSource.derivedCollections]
- images ↔ WallpaperImage (to-many, delete rule: Nullify) [inverse of WallpaperImage.collections]

---

## Entity 4: DisplaySetting

Attributes:
- id: UUID
- screenID: String
- changeInterval: Double, default 3600

No relationships.

---

## Delete Rules Summary
- ImageSource → images (WallpaperImage): Cascade
- ImageSource → derivedCollections (Collection): Cascade
- Collection → images (WallpaperImage): Nullify
- WallpaperImage → source (ImageSource): Nullify
- WallpaperImage → collections (Collection): Nullify
- Collection → sourceImageSource (ImageSource): Nullify

---

## Code Style
- All comments must be in English

## Acceptance Criteria
- Model compiles without warnings
- All entities, attributes, relationships, and delete rules exactly match the specification
- No isActive field exists anywhere in the model
- Lightweight migration works (no custom mapping model needed for simple additions)
```

---

## T03 · 常量与通知定义

```
You are an expert macOS developer. Your task is to implement T03: Constants and Notifications for SpotView.

## Prerequisites
- T01 is complete.

## Files to Create

### Utilities/Constants.swift

Define a Constants struct with the following static properties. All values are final and must not be changed:

// Panel
static let popoverWidth: CGFloat = 380
static let buttonAreaWidth: CGFloat = 30
static let buttonSpacing: CGFloat = 12

// Thumbnail container (Panel)
static let thumbnailContainerSize: CGFloat = 220
static let thumbnailBorderThickness: CGFloat = 3
static let thumbnailAspectRatioMin: CGFloat = 0.5
static let thumbnailAspectRatioMax: CGFloat = 2.0

// Thumbnail container (Displays page)
static let displaysAvatarSize: CGFloat = 80

// Collections
static let maxCollections: Int = 32
static let defaultCollectionPreference: Int16 = 50

// Ratings
static let defaultLikeRating: Int16 = 50
static let defaultDislikeRating: Int16 = -50

// Scheduling parameters
static let recentAccessPenalty: Double = 0.5
static let accessCountThreshold: Int32 = 10
static let accessFrequencyPenalty: Double = 0.67
static let minimumImageWeight: Double = 1.0
static let defaultCollectionWeightRatio: Double = 0.7
static let defaultDecayInterval: TimeInterval = 86400

// Default scheduling interval
static let defaultSchedulingInterval: TimeInterval = 3600

// Batch processing
static let importBatchSize: Int = 100
static let imageManagerPageSize: Int = 200

// Settings window
static let settingsWindowWidth: CGFloat = 700
static let settingsWindowHeight: CGFloat = 500
static let settingsWindowMinWidth: CGFloat = 600
static let settingsWindowMinHeight: CGFloat = 400

// Settings title bar
static let settingsTitleBarHeight: CGFloat = 52

// Image Manager window
static let imageManagerWindowWidth: CGFloat = 1100
static let imageManagerWindowHeight: CGFloat = 700
static let imageManagerMinWidth: CGFloat = 900
static let imageManagerMinHeight: CGFloat = 600
static let imageManagerLeftColumnWidth: CGFloat = 160
static let imageManagerRightColumnWidth: CGFloat = 160

// Supported image file extensions (hardcoded, not exposed in UI)
static let supportedImageExtensions = ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"]

// Collection color pool (12 colors, assigned in rotation)
static let collectionColors = ["red", "orange", "yellow", "green", "mint", "teal",
                               "cyan", "blue", "indigo", "purple", "pink", "brown"]

// Default sync interval
static let defaultSyncInterval: TimeInterval = 86400


### Utilities/Notifications.swift

Extend Notification.Name with the following cases. Include comments explaining userInfo keys and threading requirements:

// Posted when wallpaper changes on a screen
// userInfo: ["screen": NSScreen, "wallpaperImage": WallpaperImage]
// Must be posted on the main thread
static let wallpaperDidChange

// Posted when all images are blocked and scheduling cannot proceed
// userInfo: nil
// Must be posted on the main thread
static let allImagesBlocked

// Posted when an image source finishes scanning (initial or manual refresh)
// userInfo: ["imageSource": ImageSource]
// Must be posted on the main thread
static let imageSourceScanCompleted

// Posted when an image source content changes via FSEvents
// userInfo: ["imageSource": ImageSource]
// Must be posted on the main thread
static let imageSourceDidUpdate

// Posted when an image source folder path is no longer accessible
// userInfo: ["imageSource": ImageSource]
// Reserved for V1.1, defined here for future use
static let imageSourcePathLost

## Code Style
- All comments must be in English

## Acceptance Criteria
- Both files compile without errors
- All constants and notification names exactly match the specification
- No values are hardcoded elsewhere in the project — always reference Constants.*

---

## Additional: Localization Files

Also create the two Localizable.strings files for internationalization.

### en.lproj/Localizable.strings
Include English strings for all UI text in the app. Key format: "module.element.description"

Examples:
```
// General
"general.launch_at_login.title" = "Launch at login";
"general.launch_at_login.subtitle" = "Start SpotView when you log in";
"general.language.title" = "Language";
"general.language.english" = "English";
"general.language.chinese" = "简体中文";
"general.language.system" = "Follow System";
"general.language.restart_hint" = "Language change will take effect after restarting SpotView.";
"general.color_scheme.title" = "Color Scheme";
"general.color_scheme.light" = "Light";
"general.color_scheme.dark" = "Dark";
"general.color_scheme.system" = "System";
"general.sync_interval.title" = "Sync Interval";
"general.cache.title" = "Cache";
"general.cache.location" = "Cache Location";
"general.cache.show_in_finder" = "Show in Finder";
"general.cache.current_size" = "Current Size";
"general.cache.calculating" = "Calculating...";
"general.cache.clear" = "Clear Cache";
"general.cache.clear_confirm_title" = "Clear all thumbnail cache?";
"general.cache.clear_confirm_message" = "Thumbnails will be regenerated as needed.";

// Gallery
"gallery.tab.sources" = "Image Sources";
"gallery.tab.collections" = "Collections";
"gallery.sources.add" = "+ Add Folder";
"gallery.sources.as_collection" = "As Collection";
"gallery.collections.create" = "+ Create";
"gallery.collections.preference" = "Preference";
"gallery.blocked.title" = "Blocked Images";
"gallery.blocked.restore" = "Restore";
"gallery.blocked.empty" = "No blocked images";

// Displays
"displays.change_interval.title" = "Change Interval";
"displays.interval.5seconds" = "Every 5 Seconds";
"displays.interval.1minute" = "Every Minute";
"displays.interval.5minutes" = "Every 5 Minutes";
"displays.interval.15minutes" = "Every 15 Minutes";
"displays.interval.30minutes" = "Every 30 Minutes";
"displays.interval.1hour" = "Every Hour";
"displays.interval.1day" = "Every Day";

// Advanced
"advanced.scheduling_weight.title" = "Scheduling Weight";
"advanced.collection_preference" = "Collection";
"advanced.image_rating" = "Image";
"advanced.decay.title" = "Recent use decay time";
"advanced.restore_defaults" = "Restore Defaults";
"advanced.restore_defaults.confirm_title" = "Reset to defaults?";
"advanced.restore_defaults.confirm_message" = "Weights will be 70%%/30%%, decay time 24 hours.";

// Panel
"panel.block.alert_title" = "Block this wallpaper?";
"panel.block.alert_message" = "This wallpaper will no longer appear. You can restore it from Gallery > Blocked Images.";
"panel.block.confirm" = "Block";
"panel.block.cancel" = "Cancel";

// Common
"common.delete" = "Delete";
"common.cancel" = "Cancel";
"common.rename" = "Rename";
"common.show_in_finder" = "Show in Finder";
"common.refresh" = "Manual Refresh";
```

### zh-Hans.lproj/Localizable.strings
Same keys, Chinese values:
```
// General
"general.launch_at_login.title" = "开机启动";
"general.launch_at_login.subtitle" = "登录时自动启动 SpotView";
"general.language.title" = "语言";
"general.language.english" = "English";
"general.language.chinese" = "简体中文";
"general.language.system" = "跟随系统";
"general.language.restart_hint" = "语言更改将在重启 SpotView 后生效。";
"general.color_scheme.title" = "外观";
"general.color_scheme.light" = "浅色";
"general.color_scheme.dark" = "深色";
"general.color_scheme.system" = "跟随系统";
"general.sync_interval.title" = "同步间隔";
"general.cache.title" = "缓存";
"general.cache.location" = "缓存位置";
"general.cache.show_in_finder" = "在 Finder 中显示";
"general.cache.current_size" = "当前大小";
"general.cache.calculating" = "计算中...";
"general.cache.clear" = "清除缓存";
"general.cache.clear_confirm_title" = "清除所有缩略图缓存？";
"general.cache.clear_confirm_message" = "缩略图将在需要时自动重新生成。";

// Gallery
"gallery.tab.sources" = "图片源";
"gallery.tab.collections" = "集合";
"gallery.sources.add" = "+ 添加本地文件夹";
"gallery.sources.as_collection" = "加入集合";
"gallery.collections.create" = "+ 创建";
"gallery.collections.preference" = "偏好";
"gallery.blocked.title" = "屏蔽的图片";
"gallery.blocked.restore" = "恢复";
"gallery.blocked.empty" = "没有被屏蔽的图片";

// Displays
"displays.change_interval.title" = "切换间隔";
"displays.interval.5seconds" = "每5秒";
"displays.interval.1minute" = "每分钟";
"displays.interval.5minutes" = "每5分钟";
"displays.interval.15minutes" = "每15分钟";
"displays.interval.30minutes" = "每30分钟";
"displays.interval.1hour" = "每小时";
"displays.interval.1day" = "每天";

// Advanced
"advanced.scheduling_weight.title" = "调度权重";
"advanced.collection_preference" = "集合偏好";
"advanced.image_rating" = "图片评分";
"advanced.decay.title" = "最近使用衰减时间";
"advanced.restore_defaults" = "恢复默认设置";
"advanced.restore_defaults.confirm_title" = "恢复默认设置？";
"advanced.restore_defaults.confirm_message" = "权重将恢复为 70%%/30%%，衰减时间恢复为 24 小时。";

// Panel
"panel.block.alert_title" = "屏蔽这张图片？";
"panel.block.alert_message" = "屏蔽后它将不再作为壁纸显示，你可以在 Gallery 页面的 Blocked Images 中恢复它。";
"panel.block.confirm" = "确认屏蔽";
"panel.block.cancel" = "取消";

// Common
"common.delete" = "删除";
"common.cancel" = "取消";
"common.rename" = "重命名";
"common.show_in_finder" = "在 Finder 中显示";
"common.refresh" = "手动刷新";
```

## Localization Acceptance Criteria
- Both .strings files created with matching keys
- All UI strings use NSLocalizedString or SwiftUI Text localization
- No hardcoded UI strings anywhere in the codebase
```

---

## T04 · Repository 层

```
You are an expert macOS developer. Your task is to implement T04: Repository Layer for SpotView.

## Prerequisites
- T01, T02, T03 are complete.
- Core Data entities: WallpaperImage, ImageSource, Collection, DisplaySetting exist.

## Overview
Implement 4 repository classes. Each repository encapsulates all Core Data operations for one entity. Use concrete classes (not protocols). All repositories receive an NSManagedObjectContext via initializer injection.

## Rules
- All write operations use a background context
- All read operations use the main context
- All comments must be in English
- No force unwraps

---

## ImageSourceRepository

Methods:
- fetchAll() -> [ImageSource]  // sorted by name ascending
- fetch(by id: UUID) -> ImageSource?
- add(path: URL, name: String) -> ImageSource  // useAsCollection defaults to false
- rename(_ source: ImageSource, to name: String)
- setAsCollection(_ source: ImageSource, enabled: Bool)
- delete(_ source: ImageSource)
  // IMPORTANT: Before deleting, call ThumbnailService.shared.deleteThumbnails(for:)
  // for every image in source.images to clean up disk cache files

---

## WallpaperImageRepository

Methods:
- fetchAll(in source: ImageSource, offset: Int = 0, limit: Int = 0) -> [WallpaperImage]
  // sorted by fileName ascending
  // if limit > 0, apply pagination (fetchOffset and fetchLimit)
- fetch(by url: URL) -> WallpaperImage?  // used for deduplication during import
- fetchBlocked() -> [WallpaperImage]  // predicate: isBlocked == true, sorted by fileName
- add(url: URL, in source: ImageSource) -> WallpaperImage
  // set: id=UUID(), fileName=url.lastPathComponent, rating=0,
  //      isBlocked=false, accessCount=0, needsThumbnailGeneration=true
- updateRating(_ image: WallpaperImage, rating: Int16)
- setBlocked(_ image: WallpaperImage, blocked: Bool)
- updateLastAccess(_ image: WallpaperImage)
  // set lastAccessDate = Date(), accessCount += 1
- delete(_ image: WallpaperImage)
  // IMPORTANT: Call ThumbnailService.shared.deleteThumbnails(for:) before deleting

---

## CollectionRepository

Methods:
- fetchAll() -> [Collection]
  // sorted by createdAt descending (newest first) — used by Gallery page
- fetchAllForManager() -> [Collection]
  // predicate: sourceType == 0 (manual only)
  // sorted by managerSortOrder ascending — used by Image Manager left column
- createManual(name: String) -> Collection
  // sourceType = 0, preferenceLevel = 50, createdAt = Date()
  // managerSortOrder = fetchAll().count  // new collection goes last in manager
  // color = autoAssignColor()
- createFolder(for source: ImageSource) -> Collection
  // sourceType = 1, sourceImageSource = source
  // preferenceLevel = 50, createdAt = Date()
  // topic = source.name, color = autoAssignColor()
  // managerSortOrder = fetchAll().count
- rename(_ collection: Collection, to name: String)
- updatePreference(_ collection: Collection, level: Int16)
- updateManagerSortOrder(_ collections: [Collection])
  // batch update: set managerSortOrder = index for each collection
- addImage(_ image: WallpaperImage, to collection: Collection)
- removeImage(_ image: WallpaperImage, from collection: Collection)
- delete(_ collection: Collection)
  // CRITICAL: if collection.sourceType == 1,
  //           set collection.sourceImageSource?.useAsCollection = false BEFORE deleting
  //           This keeps ImageSource list in sync with Collection list

Private helper:
- autoAssignColor() -> String
  // cycles through Constants.collectionColors based on current collection count

---

## DisplaySettingRepository

Methods:
- fetch(for screenID: String) -> DisplaySetting?
- setInterval(_ interval: TimeInterval, for screenID: String)
  // Upsert semantics: update if exists, create if not
  // Default changeInterval = Constants.defaultSchedulingInterval (3600)

---

## Code Style
- All comments must be in English
- No protocol abstractions needed
- Save context after every write operation with try? context.save()

## Acceptance Criteria
- All 4 repositories compile without errors
- CollectionRepository.delete() correctly sets useAsCollection = false for folder collections
- ImageSourceRepository.delete() and WallpaperImageRepository.delete() call ThumbnailService cleanup
- DisplaySettingRepository.setInterval() has upsert semantics
- fetchAll() and fetchAllForManager() use different sort descriptors
```

---

## T05 · ThumbnailService

```
You are an expert macOS developer. Your task is to implement T05: ThumbnailService for SpotView.

## Prerequisites
- T01, T02, T03, T04 are complete.

## Overview
ThumbnailService generates and manages thumbnail cache files for wallpaper images. It uses two OperationQueues with different priorities to balance responsiveness and background processing.

## File to Create
Services/ThumbnailService.swift

## Thumbnail Sizes

enum ThumbnailSize: String {
    case thumbnail = "thumbnail"  // 120x80px, used in list views
    case medium = "medium"        // 220x220px, used in Panel and Displays page
}

## Cache File Path

func thumbnailPath(for image: WallpaperImage, size: ThumbnailSize) -> URL {
    // ~/Library/Caches/SpotView/Thumbnails/{imageID}_{size}.jpg
}

## Two Priority Queues

High priority queue:
- maxConcurrentOperationCount = 2
- qualityOfService = .userInitiated
- Used when UI needs a thumbnail immediately

Low priority queue:
- maxConcurrentOperationCount = 1
- qualityOfService = .background
- Used for bulk generation after import

## Methods

### generateThumbnailUrgent(for image: WallpaperImage) async
- Cancel the same image's operation in low priority queue if pending
- Add to high priority queue immediately
- Generate both .thumbnail and .medium sizes

### generateThumbnails(for images: [WallpaperImage]) async
- Add each image to low priority queue
- Generate both sizes per image
- Does not block the caller

### deleteThumbnails(for image: WallpaperImage)
- Synchronously remove both thumbnail files from disk
- Ignore errors silently (file may not exist)

### Private: generateThumbnail(for image: WallpaperImage, size: ThumbnailSize)
- Read original image from image.url
- Resize to target size using NSImage / CGImageSource
- Save as JPEG to thumbnailPath
- After saving, update image.thumbnailPath and image.needsThumbnailGeneration = false in Core Data (background context)

## Thumbnail Size Rules
- medium size is always 220x220px square regardless of display aspect ratio
- SwiftUI handles the aspectFit/aspectFill rendering at display time
- Do not generate per-display-size thumbnails

## Code Style
- All comments must be in English
- Use async/await and Task for concurrency
- Use background Core Data context for all write operations

## Acceptance Criteria
- Thumbnails are saved to the correct cache path
- High priority tasks execute before low priority tasks
- deleteThumbnails() correctly removes both files
- Thumbnail generation does not block the main thread
```

---

## T06 · ImageSourceService

```
You are an expert macOS developer. Your task is to implement T06: ImageSourceService for SpotView.

## Prerequisites
- T01–T05 are complete.

## File to Create
Services/ImageSourceService.swift

## Overview
ImageSourceService handles adding/removing image sources and scanning their contents. It coordinates between the filesystem, Core Data, and ThumbnailService.

## Supported File Extensions
Use Constants.supportedImageExtensions: ["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"]

## Methods

### addImageSource(path: URL) async
1. Create ImageSource record via ImageSourceRepository
2. Post .imageSourceScanCompleted on main thread (so UI shows "? images" state)
3. Trigger fullScan(source:) asynchronously

### deleteImageSource(_ source: ImageSource) async
1. Call ImageSourceRepository.delete() which handles thumbnail cleanup and cascade deletion

### fullScan(source: ImageSource) async
Used for: first-time add, manual refresh, periodic sync
1. Scan folder at source.path for supported file types
2. Load all existing URLs from Core Data into a Set<URL> (one query, O(1) lookup)
3. Calculate diff: toAdd = diskURLs - dbURLs, toDelete = dbURLs - diskURLs
4. Process toAdd in batches of Constants.importBatchSize (100) using background context
5. Delete removed files from Core Data
6. Post .imageSourceScanCompleted on main thread
7. Trigger ThumbnailService.generateThumbnails() for newly added images

### handleFileAdded(url: URL, in source: ImageSource) async
Used by FSEvents for incremental updates
1. Check extension is supported
2. Check not already in database (deduplication)
3. Add to Core Data via WallpaperImageRepository
4. Post .imageSourceDidUpdate on main thread
5. Call ThumbnailService.generateThumbnailUrgent() for the new image

### handleFileRemoved(url: URL, in source: ImageSource) async
Used by FSEvents for incremental updates
1. Find record by URL
2. Delete via WallpaperImageRepository (handles thumbnail cleanup)
3. Post .imageSourceDidUpdate on main thread

## Threading Rules
- All disk I/O and Core Data writes on background thread
- All NotificationCenter posts on main thread (use await MainActor.run { })
- App launch does NOT trigger a scan — scanning only happens on explicit add or sync schedule

## Code Style
- All comments must be in English

## Acceptance Criteria
- Adding an image source scans the folder and creates WallpaperImage records
- Batch import works without blocking UI
- Notifications are posted on main thread
- Duplicate detection prevents adding the same image twice
- App startup does NOT trigger any scan
```

---

## T07 · FileMonitorService

```
You are an expert macOS developer. Your task is to implement T07: FileMonitorService for SpotView.

## Prerequisites
- T01–T06 are complete.

## File to Create
Services/FileMonitorService.swift

## Overview
FileMonitorService uses FSEvents to watch all image source folders for file changes. It handles debouncing to avoid excessive processing on bulk operations.

## Key Design Decisions
- Use kFSEventStreamCreateFlagFileEvents to receive file-level events (not just directory-level)
- 2-second debounce: batch rapid events into a single callback
- Only handle itemCreated and itemRemoved events
- Store one FSEventStreamRef per ImageSource, keyed by ImageSource.id

## Properties
- eventStreams: [UUID: FSEventStreamRef]  // key = ImageSource.id
- debounceTimers: [UUID: Timer]           // key = ImageSource.id

## Methods

### startMonitoring()
- Fetch all ImageSources from repository
- Call addMonitor(for:) for each

### stopMonitoring()
- Stop and invalidate all streams
- Clear eventStreams dictionary

### addMonitor(for source: ImageSource)
- Create FSEventStream for source.path
- Use kFSEventStreamCreateFlagFileEvents flag
- Latency: 2.0 seconds (debounce window)
- Store stream in eventStreams[source.id]
- Schedule on main run loop and start

### removeMonitor(for source: ImageSource)
- Stop and invalidate the stream for source.id
- Remove from eventStreams

### Private: handleEvents(paths: [String], flags: [FSEventStreamEventFlags], for source: ImageSource)
- For each (path, flag) pair:
  - If flag contains kFSEventStreamEventFlagItemCreated:
      → call imageSourceService.handleFileAdded(url:in:)
  - If flag contains kFSEventStreamEventFlagItemRemoved:
      → call imageSourceService.handleFileRemoved(url:in:)
  - If flag contains kFSEventStreamEventFlagMustScanSubDirs:
      → trigger imageSourceService.fullScan(source:) as fallback

## Code Style
- All comments must be in English
- Use Swift's withUnsafeMutablePointer for FSEventStreamContext

## Acceptance Criteria
- Adding an image to a monitored folder → WallpaperImage record created in database
- Removing an image from a monitored folder → WallpaperImage record deleted from database
- Bulk adding 500 images → debounce fires once, not 500 times
- mustScanSubDirs flag triggers full scan fallback
```

---

## T08 · SyncService

```
You are an expert macOS developer. Your task is to implement T08: SyncService for SpotView.

## Prerequisites
- T01–T07 are complete.

## File to Create
Services/SyncService.swift

## Overview
SyncService runs periodic full scans of all image sources to catch any changes that FSEvents may have missed (e.g., changes made while the app was not running).

## Key Design Decisions
- Runs on .background priority — must not affect app performance
- Mutex flag prevents concurrent scans
- App startup does NOT trigger an immediate scan
- Interval is user-configurable via UserDefaults key "syncInterval"

## Implementation

class SyncService {
    private let imageSourceService: ImageSourceService
    private let imageSourceRepo: ImageSourceRepository
    private var syncTimer: Timer?
    private var isSyncing = false  // mutex flag

    init(imageSourceService: ImageSourceService, imageSourceRepo: ImageSourceRepository)

    func start(interval: TimeInterval)
    // Schedule a repeating Timer with the given interval
    // Timer fires a Task(priority: .background) { await self.startFullSync() }

    func stop()
    // Invalidate and nil the timer

    func startFullSync() async
    // CRITICAL: mutex check first
    // guard !isSyncing else {
    //     print("[SyncService] Sync already in progress, skipping.")
    //     return
    // }
    // isSyncing = true
    // defer { isSyncing = false }  // always reset, even on error
    //
    // Loop through all image sources and call imageSourceService.fullScan(source:)
}

## Threading
- Timer fires on main thread, immediately dispatches to background Task
- fullScan work happens on background thread inside ImageSourceService
- isSyncing flag access should be on main thread (timer and Task start both on main)

## Code Style
- All comments must be in English

## Acceptance Criteria
- Timer fires at the configured interval
- Concurrent scan attempts are skipped (mutex works correctly)
- defer ensures isSyncing is always reset even if fullScan throws
- Background priority does not impact UI responsiveness
```

---

## T09 · WallpaperScheduler

```
You are an expert macOS developer. Your task is to implement T09: WallpaperScheduler for SpotView.

## Prerequisites
- T01–T08 are complete.

## File to Create
Services/WallpaperScheduler.swift

## Overview
WallpaperScheduler manages independent timers for each connected display. At each interval it selects a wallpaper using a two-layer weighted random algorithm and sets it via NSWorkspace.

## Timer Management

Properties:
- timers: [String: Timer]  // key = screenID (NSScreen unique identifier)

func start()
- Create a timer for each screen in NSScreen.screens
- Register for NSApplication.didChangeScreenParametersNotification

func stop()
- Invalidate all timers and clear dictionary

func refreshWallpaper(for screen: NSScreen)
- Immediately call scheduleNext(for: screen)
- Reset that screen's timer (restart interval from now)

Hotplug handling (@objc screensDidChange):
- New screens: call startTimer(for:) for screens not in timers dict
- Removed screens: invalidate and remove timers for disconnected screens

Timer precision: Simple restart on app launch — do NOT record last change time.

---

## Two-Layer Weighted Random Algorithm

### Layer 1: Select Collection (by preferenceLevel)

func selectCollection() -> Collection?
1. Fetch all collections
2. Filter out collections where ALL images are blocked
3. If empty → return nil (trigger allImagesBlocked notification)
4. Roulette wheel selection weighted by preferenceLevel:
   - Sum all weights
   - Pick random in 0..<total
   - Walk the list subtracting weights until <= 0

### Layer 2: Select Image (by imageWeight)

func selectImage(from collection: Collection) -> WallpaperImage?
1. Filter out isBlocked images
2. Calculate weight for each image
3. Roulette wheel selection

func imageWeight(for image: WallpaperImage) -> Double
- base = 50.0 + Double(image.rating)
- Recent access penalty: if lastAccessDate is within decayInterval hours → multiply by Constants.recentAccessPenalty (0.5)
  - Read decayInterval from UserDefaults key "decayInterval", default Constants.defaultDecayInterval
- Frequency penalty: if accessCount > Constants.accessCountThreshold (10) → multiply by Constants.accessFrequencyPenalty (0.67)
- Return max(base, Constants.minimumImageWeight)  // never below 1.0

---

## Setting the Wallpaper

func setWallpaper(_ image: WallpaperImage, for screen: NSScreen)
- Use NSWorkspace.shared.setDesktopImageURL(_:for:options:)
- Options:
    .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue
    .allowClipping: true
- After setting: call wallpaperImageRepo.updateLastAccess(image)
- Post .wallpaperDidChange notification on main thread:
    userInfo: ["screen": screen, "wallpaperImage": image]

---

## Notifications

When all images are blocked:
- Post .allImagesBlocked on main thread
- Do not change current wallpaper

All notifications MUST be posted on the main thread:
await MainActor.run { NotificationCenter.default.post(...) }

---

## Code Style
- All comments must be in English
- Read weight parameters from UserDefaults at runtime (not cached at init)
  so changes in Advanced settings take effect immediately

## Acceptance Criteria
- Wallpaper changes at configured interval on each display independently
- After clicking refresh (🔄), wallpaper changes immediately and timer resets
- Hotplug: new display gets its own timer, removed display timer is cleaned up
- All images blocked → .allImagesBlocked posted, wallpaper unchanged
- .wallpaperDidChange notification posted on main thread after every change
- Weight calculation respects rating, recency, and frequency penalties
```

---

## T10 · LaunchAtLoginService

```
You are an expert macOS developer. Your task is to implement T10: LaunchAtLoginService for SpotView.

## Prerequisites
- T01 is complete.

## File to Create
Services/LaunchAtLoginService.swift

## Implementation

import ServiceManagement

class LaunchAtLoginService {

    // Returns true if the app is registered to launch at login
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    // Register app to launch at login
    func enable() {
        try? SMAppService.mainApp.register()
    }

    // Unregister app from launch at login
    func disable() {
        try? SMAppService.mainApp.unregister()
    }
}

## Notes
- SMAppService requires macOS 13.0+, which matches our deployment target
- No entitlements or background modes needed for SMAppService
- Errors from register/unregister are silently ignored in V1.0

## Code Style
- All comments must be in English

## Acceptance Criteria
- Enabling launch at login and restarting the Mac causes the app to start automatically
- Disabling removes the app from login items
- isEnabled correctly reflects the current registration state
```

---

## T11 · Settings 窗口骨架

```
You are an expert macOS developer using SwiftUI. Your task is to implement T11: Settings Window Skeleton for SpotView.

## Prerequisites
- T01–T03 are complete.

## Files to Create
- Views/Settings/SettingsView.swift
- Views/Settings/SidebarView.swift

## Window Specification
- Default size: 700x500 (Constants.settingsWindowWidth x settingsWindowHeight)
- Minimum size: 600x400 (Constants.settingsWindowMinWidth x settingsWindowMinHeight)
- Style: macOS System Settings style (NavigationSplitView)

## Sidebar Navigation Items (in order)
1. General   — SF Symbol: "gearshape"
2. Gallery   — SF Symbol: "photo.on.rectangle.angled"
3. Displays  — SF Symbol: "display.2"
4. Advanced  — SF Symbol: "gearshape.2"
5. About     — SF Symbol: "person.crop.circle.badge.questionmark"

## SF Symbol Rules
Use ONLY the icons listed above and in the Icon Spec below. Do not substitute other icons.

## Icon Spec (complete reference)
// Menu bar
photo.tv                                — menu bar icon

// Sidebar
gearshape                               — General
photo.on.rectangle.angled               — Gallery
display.2                               — Displays
gearshape.2                             — Advanced
person.crop.circle.badge.questionmark   — About

// Panel bottom bar
gearshape.fill                          — Settings button
power                                   — Quit button

// Panel action buttons
arrow.clockwise                         — Refresh
heart / heart.fill                      — Like (inactive / active, fixed red)
hand.thumbsdown / hand.thumbsdown.fill  — Dislike (inactive / active, fixed orange)
nosign                                  — Block

// Expand/collapse
chevron.down / chevron.up               — Collapsed / Expanded

// Collection icons
photo.stack                             — Manual collection
folder                                  — Folder collection

// Thumbnail states
photo.slash                             — Load failed
rectangle.dashed                        — Empty state (no image source)

Default selected: General

## Title Bar Implementation
Each detail page must have a custom title bar at the top. Implement a reusable SettingsTitleBar view:

struct SettingsTitleBar: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Constants.settingsTitleBarHeight)  // 52px
                .padding(.horizontal, 20)
            Divider()
        }
    }
}

## Detail Area Layout
Each page uses this structure:
VStack(spacing: 0) {
    SettingsTitleBar(title: selectedPage.title)
    // Page content fills remaining space
    PageContentView()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
}

## Placeholder Pages
For T11, each page shows a placeholder:
Text("General — coming in T13")
Text("Gallery — coming in T14")
etc.

These will be replaced in their respective tasks.

## Code Style
- All comments must be in English
- Use NavigationSplitView for sidebar + detail layout
- selectedPage as @State in SettingsView

## Acceptance Criteria
- Settings window opens from Panel ⚙️ button
- Sidebar shows all 5 items with correct icons
- Clicking each item shows the correct placeholder text
- Title bar shows correct page title at 52px height
- Window respects min size constraints
```

---

## T12 · DisplayCardViewModel + Panel UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T12: DisplayCardViewModel and Panel UI for SpotView.

## Prerequisites
- T01–T09 are complete. WallpaperScheduler, repositories, and ThumbnailService exist.

## Reference Document
Read SpotView_Panel_UI_Spec.md in full before implementing. All UI decisions are documented there.

## Files to Create
- ViewModels/DisplayCardViewModel.swift
- ViewModels/PanelViewModel.swift
- Views/Panel/PanelView.swift
- Views/Panel/DisplayCardView.swift
- Views/Panel/ThumbnailAvatarView.swift   ← reusable component
- Views/Panel/ButtonColumnView.swift

---

## ThumbnailAvatarView (Reusable Component)

This is a standalone reusable view used in both Panel and Displays page.

Parameters:
- screen: NSScreen
- thumbnailImage: NSImage?
- containerSize: CGFloat  // 220 for Panel, 80 for Displays

Three-layer structure:
1. Square container (containerSize × containerSize), background = panel background color (NOT black)
2. Display border (straight rectangle, NOT rounded, 3px, dark gray) — sized by aspect ratio
3. Wallpaper image inside border

Border size calculation:
let ratio = screen.frame.width / screen.frame.height
if ratio >= Constants.thumbnailAspectRatioMin && ratio <= Constants.thumbnailAspectRatioMax {
    // aspectFit: fill container proportionally
    if ratio >= 1.0 {
        borderWidth = containerSize
        borderHeight = containerSize / ratio
    } else {
        borderHeight = containerSize
        borderWidth = containerSize * ratio
    }
} else {
    // aspectFill: fill entire square (extreme aspect ratios like 21:9)
    borderWidth = containerSize
    borderHeight = containerSize
}

Loading states:
- nil image → gray placeholder + ProgressView centered
- loaded → show wallpaper image
- (use .onAppear to trigger thumbnail load)

---

## DisplayCardViewModel

@Published properties:
- screen: NSScreen
- currentWallpaper: WallpaperImage?
- thumbnailImage: NSImage?
- isLiked: Bool       // rating > 0
- isDisliked: Bool    // rating < 0
- showBlockAlert: Bool = false  // triggers Alert in View, does NOT close Popover

Methods:
- refresh(): call wallpaperScheduler.refreshWallpaper(for: screen)
- like(): toggle — if already liked set rating=0, else set rating=Constants.defaultLikeRating
- dislike(): toggle — if already disliked set rating=0, else set rating=Constants.defaultDislikeRating
- requestBlock(): set showBlockAlert = true (DO NOT close Popover)
- confirmBlock(): set isBlocked=true on currentWallpaper, showBlockAlert = false
- updateWallpaper(_ image: WallpaperImage): update all @Published properties + load thumbnail

Notification listener:
- Subscribe to .wallpaperDidChange in init()
- Filter by matching screen
- Call updateWallpaper() on main thread
- MUST call NotificationCenter.default.removeObserver(self) in deinit()

---

## PanelViewModel

@Published:
- isExpanded: Bool = false  // panel-level, NOT per-card, NOT persisted

Uses AppContainer.displayCardViewModels (shared globally)

---

## PanelView Layout

Panel width: Constants.popoverWidth (380px)

Structure:
VStack(spacing: 0) {
    // Region 1: Display cards
    HStack(alignment: .top) {
        // LEFT: TabView for swiping between displays
        TabView(selection: $currentPage) {
            ForEach(displayCards) { card in
                DisplayCardView(viewModel: card, isExpanded: $isExpanded)
                    .tag(card.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))

        // RIGHT: Button column — OUTSIDE TabView, does not participate in swipe
        ButtonColumnView(viewModel: displayCards[currentPage])
    }

    // Page indicator: only render when screens.count > 1
    if displayCards.count > 1 {
        PageIndicatorView(count: displayCards.count, current: $currentPage)
    }

    Divider()

    // Region 2: Bottom bar
    BottomBarView()
}

---

## DisplayCardView (left column content)

Three layers, top to bottom:
1. ThumbnailAvatarView(screen: viewModel.screen, thumbnailImage: viewModel.thumbnailImage, containerSize: Constants.thumbnailContainerSize)
2. Identity row: display name (11pt, secondary color) + chevron button
   - Full row is tappable → toggle isExpanded
   - Collapsed: chevron.down, Expanded: chevron.up
3. Detail section (only rendered when isExpanded == true):
   - File path (tappable → copy to clipboard)
   - Resolution
   - EXIF capture date
   - EXIF GPS location
   - Only show rows that have data
   - withAnimation(.easeInOut) for expand/collapse

isExpanded is passed in as @Binding from PanelView — NOT stored in DisplayCardView.

---

## ButtonColumnView

4 buttons, vertical stack:
1. 🔄 refresh: always gray, no state
2. ❤️ like: red fill when isLiked, gray otherwise (fixed red, NOT system accent color)
3. 👎 dislike: orange fill when isDisliked, gray otherwise (fixed orange, NOT system accent color)
4. 🚫 block: always gray, no state

Block button behavior:
- Calls viewModel.requestBlock()
- DO NOT close the Popover
- Alert is shown via .alert modifier on the view:

.alert("Block this wallpaper?", isPresented: $viewModel.showBlockAlert) {
    Button("Cancel", role: .cancel) { }
    Button("Block", role: .destructive) { viewModel.confirmBlock() }
} message: {
    Text("This wallpaper will no longer appear. You can restore it from Gallery > Blocked Images.")
}

---

## BottomBarView

Right-aligned buttons:
- ⚙️ Settings: open Settings window, close Popover
- ⏻ Quit: NSApplication.shared.terminate(nil)

---

## Critical Rules

1. RIGHT COLUMN (ButtonColumnView) must be OUTSIDE the TabView — it does not swipe
2. isExpanded is defined in PanelView, passed as @Binding to DisplayCardView — NOT stored in DisplayCardView
3. isExpanded does NOT reset when swiping between displays
4. isExpanded is NOT persisted — always starts as false when Panel opens
5. Block action sets showBlockAlert = true — it does NOT close the Popover
6. DisplayCardViewModel.deinit() MUST remove notification observer
7. Single display → page indicator is completely not rendered (not just hidden)
8. All three layers (thumbnail, name, detail) are driven by ONE DisplayCardViewModel

## Code Style
- All comments must be in English

## Acceptance Criteria
- Panel shows current wallpaper thumbnail for each display
- Thumbnail updates immediately when wallpaper changes
- Like/Dislike toggle correctly, with correct fixed colors
- Block alert appears inside Popover without closing it
- Expand/collapse works, state persists across display swipes
- Multi-display: swipe between cards, button column stays fixed
- Single display: no page indicator rendered
```

---

## T13 · GeneralViewModel + General UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T13: General Settings Page for SpotView.

## Prerequisites
- T10, T11 are complete. LaunchAtLoginService and SettingsTitleBar exist.

## Files to Create
- ViewModels/GeneralViewModel.swift
- Views/Settings/GeneralView.swift

## GeneralViewModel

class GeneralViewModel: ObservableObject {
    // Launch at login — delegates to LaunchAtLoginService
    var launchAtLogin: Bool { get set }

    // Appearance — stored in UserDefaults via @AppStorage
    @AppStorage("language") var language: String = "system"
    @AppStorage("colorScheme") var colorScheme: String = "system"

    // Sync interval — stored in UserDefaults
    @AppStorage("syncInterval") var syncInterval: Double = Constants.defaultSyncInterval

    // Cache info
    @Published var cacheSize: String = ""
    @Published var isCalculatingCache: Bool = false

    func calculateCacheSize()
    // Run on background thread (Task(priority: .background))
    // Enumerate ~/Library/Caches/SpotView/Thumbnails/
    // Calculate total size in bytes + file count
    // Format: "128 MB · 2,345 thumbnails"
    // Update cacheSize and isCalculatingCache on MainActor
    // Show "Calculating..." while in progress

    func clearCache()
    // Remove ~/Library/Caches/SpotView/Thumbnails/ directory
    // Show confirmation Alert before executing
    // Call calculateCacheSize() after clearing
}

## GeneralView Layout

Three groups: System / Appearance / Cache

### System group
- Launch at login: Toggle, bound to viewModel.launchAtLogin
  - Subtitle: "Start SpotView when you log in"

### Appearance group
- Language: Picker (menu style)
  - Options: "English" / "简体中文" / "Follow System"
  - Stored value: "en" / "zh" / "system"
  - After selection: save to UserDefaults, show inline hint text below picker
  - Inline hint (shown when language != "system"):
    Text("Language change will take effect after restarting SpotView.")
      .font(.system(size: 11))
      .foregroundColor(.secondary)
  - No Alert, no restart button
- Color Scheme: Picker (segmented style)
  - Options: "Light" / "Dark" / "System"
  - Stored value: "light" / "dark" / "system"
  - Apply immediately using preferredColorScheme modifier

### Cache group
- Cache location: read-only text + "Show in Finder" button
  - Path: ~/Library/Caches/SpotView/
  - Button opens folder in Finder via NSWorkspace
- Current size: show viewModel.cacheSize
  - While calculating: show ProgressView inline
- Clear Cache button:
  - Confirmation Alert: "Clear all thumbnail cache? Thumbnails will be regenerated as needed."
  - Destructive action

## Lifecycle
- Call viewModel.calculateCacheSize() in .onAppear
- Call viewModel.calculateCacheSize() again after clearing cache

## Code Style
- All comments must be in English

## Acceptance Criteria
- Launch at login toggle correctly enables/disables startup
- Color scheme change applies immediately to the app
- Cache size calculated in background, no UI freeze
- Cache clear shows confirmation, then removes files and recalculates size
- Sync interval selection is saved to UserDefaults
```

---

## T14 · GalleryViewModel + Gallery UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T14: Gallery Settings Page for SpotView.

## Prerequisites
- T01–T06, T11 are complete.

## Reference Document
Read SpotView_Settings_UI_Spec.md Section 4 in full before implementing.

## Files to Create
- ViewModels/GalleryViewModel.swift
- Views/Settings/GalleryView.swift
- Views/Settings/ImageSourceListView.swift
- Views/Settings/CollectionListView.swift
- Views/Settings/BlockedImagesView.swift

---

## GalleryViewModel

Uses 3 NSFetchedResultsControllers (FRC) — one per entity type.
DO NOT use a single FRC for all data.

FRC 1: ImageSource, sorted by name ascending
FRC 2: Collection, sorted by createdAt descending (newest first)
FRC 3: WallpaperImage, predicate: isBlocked == true, sorted by fileName ascending

All three must:
- Set delegate = self
- Call performFetch() in init()
- Update @Published arrays in controllerDidChangeContent()

@Published properties:
- imageSources: [ImageSource]
- collections: [Collection]
- blockedImages: [WallpaperImage]
- allSelectState: AllSelectState  // .all / .partial / .none

enum AllSelectState { case all, partial, none }

Private: updateAllSelectState()
- none: all imageSources have useAsCollection == false
- all: all imageSources have useAsCollection == true
- partial: mixed

Operations (delegate to repositories/services):
- addImageSource(path: URL): open NSOpenPanel, call ImageSourceService.addImageSource
- deleteImageSource(_ source: ImageSource): direct delete, no confirmation
- toggleAsCollection(_ source: ImageSource, enabled: Bool):
    If enabling: call CollectionRepository.createFolder(for:)
    If disabling: show confirmation Alert, then call CollectionRepository.delete() for the linked folder collection
- createCollection(name: String): CollectionRepository.createManual
- deleteCollection(_ collection: Collection):
    Show confirmation Alert (different text for manual vs folder collection)
    For folder collection: CollectionRepository.delete() also sets useAsCollection = false (handled in repository)
- unblockImage(_ image: WallpaperImage): WallpaperImageRepository.setBlocked(false)

---

## GalleryView Layout

Tab bar at top: "Image Sources" | "Collections"
Below tabs: tab content
Bottom (always visible): Others section with Blocked Images navigation row

---

## ImageSourceListView

Header row:
- Left: "All as Collection" label
- Right: Checkbox (checked/indeterminate/unchecked based on allSelectState)
  - Click all→unchecked: disable all As Collection
  - Click unchecked→all: enable all As Collection
  - Click partial: enable all

List items (each ImageSource):
┌─────────────────────────────────────────┐
│ 📁 Source Name                      [×] │ ← × visible on hover only
│    /path/to/folder                      │
│    156 images    As Collection  [toggle]│
└─────────────────────────────────────────┘

- Source name: double-click to enter inline edit mode (TextField)
  - Return key or click outside: save
  - Escape: cancel
- × button: visible only on hover, delete without confirmation
- Image count: show "?" while scanning, show count when done
- As Collection toggle: calls viewModel.toggleAsCollection

Right-click context menu:
- Rename (same as double-click)
- Show in Finder
- Manual Refresh
- ─────
- Delete

Bottom: "+ Add Folder" button → NSOpenPanel (canChooseFiles: false, canChooseDirectories: true)

---

## CollectionListView

Header: "Collections" title + "+ Create" button on right

List items:

Manual collection (sourceType == 0):
┌─────────────────────────────────────────┐
│ 􀣔 Collection Name                   [×] │ ← × on hover, icon: photo.stack
│    42 images · from 3 sources      [⚙️] │
│    Preference ━━━━●━━━━━━━━━━━━━━━  85  │
└─────────────────────────────────────────┘

Folder collection (sourceType == 1):
┌─────────────────────────────────────────┐
│ 📁 Collection Name                   [×] │
│    156 images                           │
│    Preference ━━━━━━━●━━━━━━━━━━━  75  │
└─────────────────────────────────────────┘

- Name: double-click to inline edit
- ⚙️ button: only on manual collections → opens Image Manager window (T18)
- × button: on hover, shows confirmation Alert
  Manual: "Delete collection「{name}」? This cannot be undone. Image files are not affected."
  Folder: "Remove「{name}」from collections? The image source data will be kept."
- Preference slider: 1-100, updates on drag end (not continuously)
- "from N sources": dynamically computed, updates when sources change

---

## BlockedImagesView

Navigation destination from Others section.

List of blocked images:
┌──────────────────────────────────────────┐
│ [thumbnail] filename.jpg        [Restore] │
│             /full/path/to/file           │
│             Source: Work Wallpapers      │
└──────────────────────────────────────────┘

- Restore button: calls viewModel.unblockImage()
- Row disappears immediately after restoring (FRC handles update)
- Empty state: "No blocked images"

---

## Critical Rules
1. GalleryViewModel MUST use 3 separate FRCs — do not try to use one FRC for multiple entity types
2. Deleting a folder collection MUST set useAsCollection = false on its ImageSource (handled in CollectionRepository, verify it works)
3. The × delete button for image sources has NO confirmation dialog
4. The × delete button for collections DOES show a confirmation Alert

## Code Style
- All comments must be in English

## Acceptance Criteria
- Adding/deleting image sources immediately updates the list
- As Collection toggle creates/removes folder collections correctly
- All-select checkbox three states work with bidirectional sync
- Deleting folder collection auto-unchecks As Collection in image source list
- Blocked Images restore works correctly
- FRC changes are reflected in UI without manual refresh
```

---

## T15 · DisplaysViewModel + Displays UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T15: Displays Settings Page for SpotView.

## Prerequisites
- T09, T11, T12 are complete. ThumbnailAvatarView and DisplayCardViewModel exist.

## Files to Create
- ViewModels/DisplaysViewModel.swift
- Views/Settings/DisplaysView.swift

## DisplaysViewModel

@Published:
- selectedScreenID: String?  // currently selected display

Computed:
- displayCards: [DisplayCardViewModel]  // read from AppContainer.displayCardViewModels (shared)
- selectedSetting: DisplaySetting?  // fetched by selectedScreenID

Methods:
- selectScreen(_ screenID: String)
- updateInterval(_ interval: TimeInterval, for screenID: String)
  → calls DisplaySettingRepository.setInterval
  → calls WallpaperScheduler to restart timer for that screen

Hotplug:
- Listen for NSApplication.didChangeScreenParametersNotification
- Update selectedScreenID if currently selected screen was disconnected

---

## DisplaysView Layout

Top section: Display Avatar bar
- Horizontal stack of ThumbnailAvatarView components
- Use Constants.displaysAvatarSize (80px) as containerSize
- Arranged left to right by screen physical position (sorted by screen.frame.minX)
- Each avatar has display name below it (11pt, centered)
- Selected avatar shows highlight border
- Tap to select

Bottom section: Settings for selected display

Change Interval picker (menu style):
Options in order:
- "Every 5 Seconds"  → 5
- "Every Minute"     → 60
- "Every 5 Minutes"  → 300
- "Every 15 Minutes" → 900
- "Every 30 Minutes" → 1800
- "Every Hour"       → 3600  (default)
- "Every Day"        → 86400

Each display has independent settings.
New displays default to Every Hour (Constants.defaultSchedulingInterval).

## Reuse ThumbnailAvatarView
Do NOT create a new thumbnail component. Import and reuse ThumbnailAvatarView from T12 with containerSize = Constants.displaysAvatarSize.

The thumbnails must update in real time (same .wallpaperDidChange notification mechanism as Panel).
Since DisplayCardViewModel is shared globally via AppContainer, the same viewModel instances are used — no duplicate notification observers.

## Code Style
- All comments must be in English

## Acceptance Criteria
- All connected displays shown as avatars sorted by physical position
- Selecting a display shows its current interval setting
- Changing interval takes effect immediately (scheduler restarts timer)
- Thumbnails reflect current wallpaper and update in real time
- Hotplug: new display appears, disconnected display disappears
```

---

## T16 · AdvancedViewModel + Advanced UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T16: Advanced Settings Page for SpotView.

## Prerequisites
- T11 is complete.

## Files to Create
- ViewModels/AdvancedViewModel.swift
- Views/Settings/AdvancedView.swift

## AdvancedViewModel

class AdvancedViewModel: ObservableObject {

    // Single slider controls both weights — they always sum to 100%
    @AppStorage("collectionWeightRatio") var collectionWeightRatio: Double = Constants.defaultCollectionWeightRatio  // 0.7

    // COMPUTED property — never stored independently
    // Always equals 1.0 - collectionWeightRatio
    var imageWeightRatio: Double { 1.0 - collectionWeightRatio }

    @AppStorage("decayInterval") var decayInterval: Double = Constants.defaultDecayInterval  // 86400

    func resetToDefaults() {
        collectionWeightRatio = Constants.defaultCollectionWeightRatio
        decayInterval = Constants.defaultDecayInterval
    }
}

IMPORTANT: imageWeightRatio must be a computed property.
Never create a separate @AppStorage for imageWeightRatio.
This guarantees collection% + image% always equals 100%.

---

## AdvancedView Layout

Group: Scheduling Weight

Left label: "Collection  X%"
Slider (0.0 to 1.0, bound to collectionWeightRatio)
Right label: "Image  Y%"

Both labels update in real time as slider moves.
Write to UserDefaults only when drag ends (.onEditingChanged { editing in if !editing { ... } })

Group: Decay

"Recent use decay time" + Picker (menu style):
- "1 hour"   → 3600
- "6 hours"  → 21600
- "12 hours" → 43200
- "24 hours" → 86400  (default)
- "48 hours" → 172800
- "72 hours" → 259200

Bottom: "Restore Defaults" button (trailing aligned)
- Confirmation Alert: "Reset to defaults? Weights will be 70%/30%, decay time 24 hours."
- Destructive confirmation

Debug mode (only in DEBUG builds):
#if DEBUG
// Weight visualization bar chart
// Collection weight bar: filled proportional to collectionWeightRatio
// Image weight bar: filled proportional to imageWeightRatio
#endif

## Code Style
- All comments must be in English

## Acceptance Criteria
- Slider updates both percentage labels in real time
- Collection% + Image% always equals 100%, guaranteed by computed property
- Decay time picker saves to UserDefaults
- Restore defaults resets both values and updates UI
- Debug visualization only visible in DEBUG builds
```

---

## T17 · About UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T17: About Page for SpotView.

## Prerequisites
- T11 is complete.

## File to Create
Views/Settings/AboutView.swift

## Layout

Centered vertically and horizontally in the content area:

1. App icon: 128x128px
   - Use NSImage(named: NSImage.applicationIconName)
   - Wrap in SwiftUI Image

2. App name: "SpotView"
   - Font: .title (system default title size)
   - Weight: semibold

3. Version number: "Version X.Y.Z"
   - Read dynamically from Bundle:
     Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
   - Font: .body
   - Color: .secondary

## Rules
- No hardcoded version string
- No update button
- No copyright text
- No links
- V1.0 is intentionally minimal

## Code Style
- All comments must be in English

## Acceptance Criteria
- App icon, name, and version displayed correctly
- Version string reads from Bundle, not hardcoded
- Layout is centered in the page content area
```

---

## T18 · ImageManagerViewModel + UI

```
You are an expert macOS developer using SwiftUI. Your task is to implement T18: Image Manager Window for SpotView.

## Prerequisites
- T01–T06, T11 are complete.

## Reference Document
Read SpotView_ImageManager_UI_Spec.md in full before implementing.

## Files to Create
- ViewModels/ImageManagerViewModel.swift
- Views/ImageManager/ImageManagerView.swift
- Views/ImageManager/CollectionColumnView.swift
- Views/ImageManager/ImageGridView.swift
- Views/ImageManager/ImageSourceColumnView.swift
- Views/ImageManager/GalleryModeView.swift

---

## Window Specification
- Default: 1100x700 (Constants.imageManagerWindowWidth x imageManagerWindowHeight)
- Minimum: 900x600 (Constants.imageManagerMinWidth x imageManagerMinHeight)
- Open as a new window (not a sheet)
- Triggered by tapping ⚙️ on a manual collection in Gallery page

---

## ImageManagerViewModel

@Published:
- collections: [Collection]           // manual only, sorted by managerSortOrder
- imageSources: [ImageSource]
- selectedImageSource: ImageSource?
- images: [WallpaperImage]            // paginated, from selected source
- selectedImageIDs: Set<NSManagedObjectID>
- viewMode: ViewMode = .grid

enum ViewMode { case list, grid, gallery }

Pagination:
- pageSize = Constants.imageManagerPageSize (200)
- currentPage: Int (private)
- loadImages(for source: ImageSource): load page 0
- loadNextPageIfNeeded(near image: WallpaperImage): load next page when within last 20 items

Keyboard shortcuts (1-9):
func handleKeyPress(_ key: Int)  // key is 1-9
// Toggle collection membership for all selectedImageIDs
// If image is IN collection[key-1] → remove
// If image is NOT in collection[key-1] → add
// Update UI immediately (color badges update without reloading list)

Drag-and-drop:
func addSelectedImages(to collection: Collection)
func removeSelectedImage(_ image: WallpaperImage, from collection: Collection)  // drag badge to trash

Sort order:
func reorderCollections(_ reordered: [Collection])
// Update managerSortOrder for all collections via CollectionRepository

---

## Three-Column Layout

HStack(spacing: 0) {
    CollectionColumnView(width: Constants.imageManagerLeftColumnWidth)
    Divider()
    ImageGridView()  // fills remaining space
    Divider()
    ImageSourceColumnView(width: Constants.imageManagerRightColumnWidth)
}

---

## CollectionColumnView (Left, 160px)

Shows manual collections only, sorted by managerSortOrder.

Each row:
- Number badge (1-9) or blank if index >= 9
- Color dot (collection.color)
- Collection name

Supports drag-to-reorder (SwiftUI .onMove or drag gesture):
- Reordering updates managerSortOrder
- Numbers 1-9 reassign dynamically

Trash drop target:
- Appears at bottom of column when user is dragging a color badge from an image
- Dropping removes that image from the corresponding collection

---

## ImageGridView (Center, adaptive width)

Top bar: view mode switcher
[List] [Grid] [Gallery]  — segmented or button group

Content driven by selectedImageSource (right column selection).
Empty state: "Select an image source from the right panel"

### List mode
Each row: small thumbnail + filename + color badges + resolution
Supports multi-select with Cmd+click and Shift+click

### Grid mode
Thumbnail grid, adaptive columns based on available width
Each cell: thumbnail + color badges in top-right corner
Color badges: up to 4 dots, overflow shows "…"

### Gallery mode (Finder Gallery style)
Upper area: large image preview
- Show filename, resolution, color badges below large image

Lower area: horizontal filmstrip of thumbnails
- Highlight current image
- Horizontally scrollable

Navigation:
- Left/right arrow keys → previous/next image
- Mouse scroll wheel → previous/next
- Trackpad left/right swipe → previous/next
- Click filmstrip thumbnail → jump to that image

IMPORTANT: Arrow keys navigate images. Number keys 1-9 assign collections.
These are separate keyboard handlers and must not conflict.

---

## ImageSourceColumnView (Right, 160px)

List of all ImageSources:
- 📁 icon + name + image count
- Tap to select → ImageGridView loads that source's images
- Selected item highlighted

---

## Color Badge System

Each collection has a color stored as a String (e.g., "red", "blue").
Map color name to SwiftUI Color:
func color(from name: String) -> Color { ... }

Badge display rules:
- Show a colored dot for each collection the image belongs to
- Sort dots by collection.managerSortOrder
- Show up to 4 dots; if more, show "…" indicator
- Badges update immediately after keyboard shortcut or drag action

---

## Keyboard Shortcut Scope
Number keys 1-9 must ONLY work when the Image Manager window is focused.
Use .focusedSceneValue or .onKeyPress with appropriate scope.
Do NOT register global keyboard shortcuts.

---

## Critical Rules
1. Center column content is driven by RIGHT column selection — not left column
2. Left column reordering changes keyboard shortcut numbers dynamically
3. Pagination: load 200 images at a time, append on scroll to bottom
4. Color badges update immediately — do not reload entire image list
5. Arrow keys = image navigation (Gallery mode only), Number keys = collection toggle (all modes)
6. All operations are in-app only — never modify, move, or delete actual files on disk

## Code Style
- All comments must be in English

## Acceptance Criteria
- Three-column layout renders correctly at all window sizes
- Keyboard shortcuts 1-9 correctly toggle collection membership
- Color badges appear immediately after assignment
- Gallery mode: arrow keys navigate, number keys assign collections without conflict
- Drag to left column adds image to collection
- Drag color badge to trash removes image from collection
- Pagination loads 200 images at a time
- Left column drag-to-reorder updates keyboard shortcut numbers
```

---

## T19 · AppContainer 完整组装

```
You are an expert macOS developer using SwiftUI. Your task is to implement T19: AppContainer Full Assembly for SpotView.

## Prerequisites
- T01–T18 are all complete. All repositories, services, and view models exist.

## Files to Modify
- App/AppContainer.swift  (replace skeleton from T01)
- App/SpotViewApp.swift   (replace placeholders from T01)

---

## AppContainer Full Implementation

class AppContainer: ObservableObject {

    // MARK: - Repositories
    let imageSourceRepo: ImageSourceRepository
    let wallpaperImageRepo: WallpaperImageRepository
    let collectionRepo: CollectionRepository
    let displaySettingRepo: DisplaySettingRepository

    // MARK: - Services
    let thumbnailService: ThumbnailService
    let imageSourceService: ImageSourceService
    let fileMonitorService: FileMonitorService
    let wallpaperScheduler: WallpaperScheduler
    let syncService: SyncService
    let launchAtLoginService: LaunchAtLoginService

    // MARK: - Shared ViewModels
    // Panel and Displays page share the SAME DisplayCardViewModel instances
    // Never create separate instances for each view
    @Published var displayCardViewModels: [DisplayCardViewModel] = []

    init(context: NSManagedObjectContext) {
        // 1. Create repositories first (no dependencies)
        // 2. Create services in dependency order:
        //    ThumbnailService → ImageSourceService → FileMonitorService
        //    WallpaperScheduler (independent)
        //    SyncService (depends on ImageSourceService)
        //    LaunchAtLoginService (independent)
        // 3. Initialize displayCardViewModels from NSScreen.screens
    }

    func start() {
        // Start all background services
        fileMonitorService.startMonitoring()
        wallpaperScheduler.start()
        let interval = UserDefaults.standard.double(forKey: "syncInterval")
        syncService.start(interval: interval > 0 ? interval : Constants.defaultSyncInterval)

        // Listen for hotplug events to update shared displayCardViewModels
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screensDidChange() {
        // Incremental update — preserve existing ViewModels
        // New screens: append new DisplayCardViewModel
        // Removed screens: remove from array
        // Re-sort by screen.frame.minX (physical left-to-right order)
    }
}

---

## SpotViewApp.swift Updates

Replace placeholders with real views:

@main
struct SpotViewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var container = AppContainer(context: PersistenceController.shared.mainContext)

    var body: some Scene {
        MenuBarExtra("SpotView", systemImage: "photo.tv") {
            PanelView()
                .environmentObject(container)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(container)
        }
    }

    init() {
        // Start all services after container is initialized
        // Note: container.start() is called in SpotViewApp body or via .onAppear
    }
}

---

## Dependency Order (must be followed exactly)

1. imageSourceRepo = ImageSourceRepository(context: mainContext)
2. wallpaperImageRepo = WallpaperImageRepository(context: mainContext)
3. collectionRepo = CollectionRepository(context: mainContext)
4. displaySettingRepo = DisplaySettingRepository(context: mainContext)
5. thumbnailService = ThumbnailService(wallpaperImageRepo: wallpaperImageRepo)
6. imageSourceService = ImageSourceService(imageSourceRepo:wallpaperImageRepo:thumbnailService:)
7. fileMonitorService = FileMonitorService(imageSourceService: imageSourceService)
8. wallpaperScheduler = WallpaperScheduler(collectionRepo:wallpaperImageRepo:displaySettingRepo:)
9. syncService = SyncService(imageSourceService:imageSourceRepo:)
10. launchAtLoginService = LaunchAtLoginService()
11. displayCardViewModels = NSScreen.screens.map { DisplayCardViewModel(screen: $0, container: self) }

## Code Style
- All comments must be in English

## Acceptance Criteria
- App launches with all services running
- Panel shows real wallpaper thumbnails
- Settings window is fully functional
- All services start in correct dependency order
- Hotplug correctly updates shared displayCardViewModels
- Both Panel and Displays page use the same DisplayCardViewModel instances (no duplicate observers)
```

---

## T20 · 端到端测试与边界情况处理

```
You are an expert macOS developer. Your task is to implement T20: End-to-End Testing and Edge Case Handling for SpotView.

## Prerequisites
- T01–T19 are all complete. The app is fully assembled.

## Overview
Review and fix all edge cases. This task does not add new features — it validates and hardens the existing implementation.

## Edge Cases to Verify and Fix

### 1. First Launch (no image sources)
- Panel empty state: show a message guiding user to add an image source in Settings
- Gallery page empty state: show appropriate empty list message
- Scheduler handles empty collections gracefully (no crash)

### 2. Large Folder Import (10,000+ images)
- UI remains responsive during import
- Image source shows "?" count while scanning
- Count updates correctly when scan completes
- Thumbnail generation runs in background without blocking UI

### 3. All Images Blocked
- .allImagesBlocked notification is posted
- Menu bar icon shows a red badge
- Wallpaper does not change
- Badge clears when at least one image is unblocked

### 4. Display Hotplug
- New display: avatar appears in Panel and Displays page, timer starts with default interval
- Disconnected display: avatar removed from both views, timer stopped
- DisplaySetting record preserved for reconnection

### 5. Delete Image Source Currently Used as Wallpaper
- Wallpaper remains on screen (OS handles it)
- Next scheduler tick selects from remaining collections
- No crash if currentWallpaper reference becomes stale

### 6. Concurrent Sync and FSEvents
- isSyncing flag prevents SyncService from running concurrently
- FSEvents incremental updates still process normally during sync (they are independent)

### 7. Rapid Like/Dislike Toggling
- rating updates correctly with each tap
- UI state (filled/unfilled heart) matches actual rating value
- Like and Dislike are mutually exclusive: setting one clears the other

### 8. Collection Limit (32 max)
- When collections.count >= Constants.maxCollections:
  - Disable "+ Create" button in Gallery
  - Disable "As Collection" toggles for image sources
  - Show tooltip or label explaining the limit

### 9. Image Manager Pagination End
- When last page loaded and user scrolls: do not attempt to load more (no empty append)
- Show "All images loaded" or simply stop silently

### 10. App Quit
- PersistenceController.save() called in applicationWillTerminate
- No unsaved Core Data changes lost
- All timers and monitors stop cleanly (no crash on exit)

## Code Style
- All comments must be in English

## Acceptance Criteria
- All 10 edge cases handled without crashes
- No data loss on any code path
- Empty states provide clear guidance to the user
- App quits cleanly without warnings in console
```

---
