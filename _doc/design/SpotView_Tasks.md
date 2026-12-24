# SpotView V1.0 任务拆分文档

> 本文档定义所有开发任务，每个任务可独立交给 AI 实现。  
> 执行顺序严格按编号，后面的任务依赖前面的任务完成。

---

## 任务总览

| 批次 | 编号 | 任务名称 | 依赖 | 预计复杂度 |
|------|------|----------|------|-----------|
| 第一批 | T01 | 项目初始化 | 无 | 低 |
| 第一批 | T02 | Core Data 模型 | T01 | 中 |
| 第一批 | T03 | 常量与通知定义 | T01 | 低 |
| 第二批 | T04 | Repository 层 | T02、T03 | 中 |
| 第三批 | T05 | ThumbnailService | T04 | 中 |
| 第三批 | T06 | ImageSourceService | T04、T05 | 中 |
| 第三批 | T07 | FileMonitorService | T06 | 中 |
| 第三批 | T08 | SyncService | T06 | 低 |
| 第三批 | T09 | WallpaperScheduler | T04 | 高 |
| 第三批 | T10 | LaunchAtLoginService | T01 | 低 |
| 第四批 | T11 | Settings 窗口骨架 | T01 | 低 |
| 第四批 | T12 | DisplayCardViewModel + Panel UI | T04、T09 | 高 |
| 第四批 | T13 | GeneralViewModel + General UI | T10、T11 | 低 |
| 第四批 | T14 | GalleryViewModel + Gallery UI | T04、T11 | 高 |
| 第四批 | T15 | DisplaysViewModel + Displays UI | T12、T11 | 中 |
| 第四批 | T16 | AdvancedViewModel + Advanced UI | T11 | 低 |
| 第四批 | T17 | About UI | T11 | 低 |
| 第四批 | T18 | ImageManagerViewModel + UI | T04、T11 | 高 |
| 第五批 | T19 | AppContainer 完整组装 | 全部 | 中 |
| 第五批 | T20 | 端到端测试与边界情况处理 | T19 | 中 |

---

## 第一批：基础设施

---

### T01 · 项目初始化

**目标**：创建 Xcode 项目，搭建应用骨架，确保应用能够启动并在菜单栏显示图标。

**交付物**：
- `SpotViewApp.swift`：@main 入口，MenuBarExtra 配置
- `AppDelegate.swift`：applicationWillTerminate 处理
- `AppContainer.swift`：空骨架，后续填充
- `PersistenceController.swift`：Core Data 栈初始化，双 Context，轻量级迁移

**具体要求**：

```swift
// SpotViewApp.swift
@main
struct SpotViewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("SpotView", systemImage: "photo.on.rectangle") {
            Text("SpotView")  // 占位，T12 替换为真实 Panel
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("Settings")  // 占位，T11 替换为真实 Settings
        }
    }
}

// AppDelegate.swift
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillTerminate(_ notification: Notification) {
        PersistenceController.shared.save()
    }
}

// PersistenceController.swift
// 双 Context：mainContext（主线程读）+ newBackgroundContext()（后台写）
// automaticallyMergesChangesFromParent = true
// 轻量级迁移选项开启
```

**验收标准**：应用启动，菜单栏出现 SF Symbol 图标，点击显示占位文字。

---

### T02 · Core Data 模型

**目标**：在 .xcdatamodeld 中定义所有实体，字段和关系必须与技术规范完全一致。

**交付物**：
- `SpotView.xcdatamodeld`

**实体清单**：

**WallpaperImage**
```
字段：id(UUID), url(URI), fileName(String), fileSize(Int64),
      resolution(String?), rating(Int16,默认0), isBlocked(Bool,默认false),
      lastAccessDate(Date?), accessCount(Int32,默认0),
      thumbnailPath(String?), needsThumbnailGeneration(Bool,默认true)
索引：id, url, rating, isBlocked, lastAccessDate
关系：source → ImageSource（多对一，Delete Rule: Nullify）
      collections ↔ Collection（多对多，Delete Rule: Nullify）
```

**ImageSource**
```
字段：id(UUID), type(String,默认"local"), name(String),
      path(URI?), useAsCollection(Bool,默认false)
注意：没有 isActive 字段，不得添加
索引：id
关系：images → WallpaperImage（一对多，Delete Rule: Cascade）
      derivedCollections → Collection（一对多，Delete Rule: Cascade）
```

**Collection**
```
字段：id(UUID), topic(String,默认"新建集合"),
      preferenceLevel(Int16,默认50), createdAt(Date),
      sourceType(Int16,默认0), color(String),
      managerSortOrder(Int16,默认0)
关系：sourceImageSource → ImageSource（多对一，可为nil，Delete Rule: Nullify）
      images ↔ WallpaperImage（多对多，Delete Rule: Nullify）
```

**DisplaySetting**
```
字段：id(UUID), screenID(String), changeInterval(Double,默认3600)
```

**验收标准**：
- 编译通过，Core Data 模型无警告
- 所有实体、字段、关系、删除规则与规范完全一致
- 没有多余字段（特别是 ImageSource 不能有 isActive）

---

### T03 · 常量与通知定义

**目标**：定义全局常量和通知名称，所有模块共用。

**交付物**：
- `Utilities/Constants.swift`
- `Utilities/Notifications.swift`

**Constants.swift 完整内容**：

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
    static let defaultDecayInterval: TimeInterval = 86400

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

    // 集合颜色池（12种，循环分配）
    static let collectionColors = ["red", "orange", "yellow", "green", "mint", "teal",
                                   "cyan", "blue", "indigo", "purple", "pink", "brown"]

    // 同步间隔默认值
    static let defaultSyncInterval: TimeInterval = 86400

    // Settings 标题栏高度
    static let settingsTitleBarHeight: CGFloat = 52
}
```

**Notifications.swift 完整内容**：

```swift
extension Notification.Name {
    // 壁纸切换完成
    // userInfo: ["screen": NSScreen, "wallpaperImage": WallpaperImage]
    // 必须在主线程发送
    static let wallpaperDidChange = Notification.Name("wallpaperDidChange")

    // 所有图片均被屏蔽
    // userInfo: nil
    // 必须在主线程发送
    static let allImagesBlocked = Notification.Name("allImagesBlocked")

    // 图片源扫描完成
    // userInfo: ["imageSource": ImageSource]
    // 必须在主线程发送
    static let imageSourceScanCompleted = Notification.Name("imageSourceScanCompleted")

    // 图片源内容变化（FSEvents 增量）
    // userInfo: ["imageSource": ImageSource]
    // 必须在主线程发送
    static let imageSourceDidUpdate = Notification.Name("imageSourceDidUpdate")

    // 图片源路径丢失（V1.1 处理，V1.0 预留定义）
    // userInfo: ["imageSource": ImageSource]
    static let imageSourcePathLost = Notification.Name("imageSourcePathLost")
}
```

**验收标准**：编译通过，所有常量和通知名称与规范完全一致。

---

## 第二批：数据层

---

### T04 · Repository 层

**目标**：实现 4 个 Repository，封装所有 Core Data 操作。

**交付物**：
- `Repositories/ImageSourceRepository.swift`
- `Repositories/WallpaperImageRepository.swift`
- `Repositories/CollectionRepository.swift`
- `Repositories/DisplaySettingRepository.swift`

**参考**：`SpotView_Tech_Spec.md` 第3节，所有方法签名和实现已完整定义。

**关键注意事项**：

```swift
// ⚠️ CollectionRepository.delete() 必须同步更新 ImageSource
func delete(_ collection: Collection) {
    if collection.sourceType == 1 {
        collection.sourceImageSource?.useAsCollection = false  // 必须！
    }
    context.delete(collection)
    try? context.save()
}

// ⚠️ CollectionRepository.createManual() 的 managerSortOrder 初始值
func createManual(name: String) -> Collection {
    collection.managerSortOrder = Int16(fetchAll().count)  // 当前集合总数
    // ...
}

// ⚠️ ImageSourceRepository.delete() 必须先清理缩略图文件
func delete(_ source: ImageSource) {
    source.images.forEach { ThumbnailService.shared.deleteThumbnails(for: $0) }
    context.delete(source)
    try? context.save()
}

// ⚠️ DisplaySettingRepository.setInterval() 是 upsert 语义
// 不存在则创建，存在则更新
```

**验收标准**：
- 4个 Repository 编译通过
- CRUD 操作正确，特别是级联删除和联动更新逻辑

---

## 第三批：服务层

---

### T05 · ThumbnailService

**目标**：实现缩略图生成、双优先级队列、缓存文件管理。

**交付物**：
- `Services/ThumbnailService.swift`

**关键规格**：
- 高优先级队列：maxConcurrentOperationCount = 2，qualityOfService = .userInitiated
- 低优先级队列：maxConcurrentOperationCount = 1，qualityOfService = .background
- medium 缩略图尺寸：220×220px（固定，不随显示器比例变化）
- thumbnail 缩略图尺寸：120×80px
- 文件命名：`{imageID}_{size}.jpg`，存储在 `~/Library/Caches/SpotView/Thumbnails/`
- `generateThumbnailUrgent()`：从低优先级队列取消该任务（如存在），加入高优先级队列

**验收标准**：
- 能正确生成两种尺寸的缩略图
- 文件保存到正确路径
- 高优先级任务优先执行

---

### T06 · ImageSourceService

**目标**：实现图片源的添加、删除、全量扫描、FSEvents 增量更新处理。

**交付物**：
- `Services/ImageSourceService.swift`

**关键规格**：
- 支持的文件类型：Constants.supportedImageExtensions 硬编码
- 全量扫描：读取磁盘文件 URL 集合，与数据库对比，增量写入（每批100张）
- 增量更新：只处理具体变化的文件，不全量扫描
- 所有通知在主线程发送
- 应用启动时不触发扫描

**验收标准**：
- 添加图片源后能正确扫描并写入数据库
- 删除图片源后级联数据全部清理
- 通知在正确时机发送

---

### T07 · FileMonitorService

**目标**：实现 FSEvents 文件监听，2秒防抖，事件分发到 ImageSourceService。

**交付物**：
- `Services/FileMonitorService.swift`

**关键规格**：
- 使用 `kFSEventStreamCreateFlagFileEvents` 获取文件级别事件
- 2秒防抖：短时间内多次事件合并为一次处理
- 区分事件类型：itemCreated → handleFileAdded，itemRemoved → handleFileRemoved
- 监听流存储在字典中：`[UUID: FSEventStreamRef]`，key 为 ImageSource.id

**验收标准**：
- 向监听文件夹添加图片 → 数据库自动新增记录
- 从监听文件夹删除图片 → 数据库自动删除记录
- 批量添加500张图片 → 防抖合并，不触发500次处理

---

### T08 · SyncService

**目标**：实现定期全量扫描，互斥防重复。

**交付物**：
- `Services/SyncService.swift`

**关键规格**：

```swift
// 互斥标志，后续任务发现前任务未完成则直接退出
guard !isSyncing else { return }
isSyncing = true
defer { isSyncing = false }  // defer 确保异常时也能重置
```

- Timer 间隔由用户设置（UserDefaults "syncInterval"），默认86400秒（每天）
- 扫描优先级：`.background`，不影响用户操作

**验收标准**：
- 定时触发全量扫描
- 前一次扫描未完成时，新触发的扫描直接退出，不并发

---

### T09 · WallpaperScheduler

**目标**：实现壁纸调度引擎，双层权重算法，多显示器独立 Timer。

**交付物**：
- `Services/WallpaperScheduler.swift`

**关键规格**：
- 每个显示器独立 Timer，key = screenID
- 壁纸填充模式：fill（allowClipping: true，scaleProportionallyUpOrDown）
- 双层轮盘赌：第一层按 preferenceLevel 选集合，第二层按 imageWeight 选图片
- imageWeight 计算：基础50 + rating + 最近使用惩罚 + 访问频率惩罚，最低为1
- 切换完成后立即发送 `.wallpaperDidChange` 通知（主线程）
- 热插拔：监听 `NSApplication.didChangeScreenParametersNotification`
- 用户点击🔄：立即切换 + 重置该显示器 Timer
- Timer 精度：应用启动时重新开始计时，不记录上次切换时间

**验收标准**：
- 按设定间隔自动切换壁纸
- 切换后发送通知，Panel 缩略图更新
- 多显示器各自独立切换
- 所有图片被屏蔽时发送 `.allImagesBlocked` 通知

---

### T10 · LaunchAtLoginService

**目标**：实现开机启动开关，使用 SMAppService。

**交付物**：
- `Services/LaunchAtLoginService.swift`

```swift
import ServiceManagement

class LaunchAtLoginService {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }
    func enable() { try? SMAppService.mainApp.register() }
    func disable() { try? SMAppService.mainApp.unregister() }
}
```

**验收标准**：开启后重启 Mac，应用自动启动。

---

## 第四批：UI 层

---

### T11 · Settings 窗口骨架

**目标**：搭建 Settings 窗口框架，实现 Sidebar 导航，各页面占位。

**交付物**：
- `Views/Settings/SettingsView.swift`：主框架，NavigationSplitView
- `Views/Settings/Sidebar.swift`：左侧导航列表

**关键规格**：
- 窗口尺寸：700×500px，最小 600×400px
- Sidebar 导航项：General / Gallery / Displays / Advanced / About
- 默认选中：General
- 风格：macOS System Settings 风格

**标题栏实现方式**：

在 detail 区域顶部手动渲染标题区域，不依赖 NSWindow 桥接：

```swift
VStack(spacing: 0) {
    // 自定义标题区域
    Text(selectedPage.title)
        .font(.system(size: 17, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Constants.settingsTitleBarHeight)  // 52px
        .padding(.horizontal, 20)
        .background(.clear)

    Divider()

    // 页面内容区域
    selectedPage.view
        .frame(maxWidth: .infinity, maxHeight: .infinity)
}
```

- 标题高度：`Constants.settingsTitleBarHeight = 52px`
- 字体：17pt Semibold
- 水平内边距：20px
- 左对齐
- 标题文字由当前选中的导航项决定，切换导航项时标题同步更新

**验收标准**：
- Settings 窗口能打开，Sidebar 导航正常
- 点击各导航项切换右侧占位内容

---

### T12 · DisplayCardViewModel + Panel UI

**目标**：实现菜单栏面板完整 UI，包含显示器 Avatar、三层结构、操作按钮、多显示器分页。

**交付物**：
- `ViewModels/DisplayCardViewModel.swift`
- `ViewModels/PanelViewModel.swift`
- `Views/Panel/PanelView.swift`
- `Views/Panel/DisplayCardView.swift`
- `Views/Panel/ThumbnailAvatarView.swift`：可复用的正方形容器组件
- `Views/Panel/ButtonColumnView.swift`

**参考文档**：`SpotView_Panel_UI_Spec.md` 全文

**关键规格**：

```
面板宽度：380px
正方形容器：220×220px
显示器边框：直角矩形，3px，深灰色
宽高比阈值：0.5~2.0（aspectFit），超出则 aspectFill
右列按钮：🔄❤️👎🚫，固定不参与 TabView 滑动
展开/折叠：面板级别状态，不随显示器切换重置，不持久化
单显示器：页码指示器完全不渲染
```

**关键注意事项**：

```swift
// ⚠️ 右列按钮在 TabView 外部
HStack {
    TabView { ... }
    ButtonColumnView(viewModel: currentCard)  // 在 TabView 外
}

// ⚠️ 🚫 屏蔽不关闭 Popover
func requestBlock() { showBlockAlert = true }

// ⚠️ DisplayCardViewModel deinit 必须移除通知监听
deinit { NotificationCenter.default.removeObserver(self) }

// ⚠️ isExpanded 在 PanelView 层，不在 DisplayCardView 层
@State private var isExpanded = false  // PanelView 中定义
```

**验收标准**：
- 面板显示当前壁纸缩略图
- 壁纸切换后缩略图立即更新
- Like/Dislike 状态正确显示
- 屏蔽 Alert 在 Popover 内弹出，不关闭 Popover
- 多显示器分页正常工作

---

### T13 · GeneralViewModel + General UI

**目标**：实现 Settings General 页面。

**交付物**：
- `ViewModels/GeneralViewModel.swift`
- `Views/Settings/GeneralView.swift`

**关键规格**：
- 三个分组：System / Appearance / Cache
- Launch at login：调用 LaunchAtLoginService
- Language：@AppStorage("language")，选项 English/中文/跟随系统
- Color Scheme：@AppStorage("colorScheme")，选项 Light/Dark/System
- Sync Interval：@AppStorage("syncInterval")，选项 每12小时/每天/每3天/每周
- cacheSize：页面出现时后台计算，计算期间显示"计算中..."
- 清除缓存：确认 Alert 后执行，完成后重新计算 cacheSize

**验收标准**：
- 所有设置项正确显示和保存
- 开机启动开关实际生效
- 缓存大小正确计算，不卡顿

---

### T14 · GalleryViewModel + Gallery UI

**目标**：实现 Settings Gallery 页面，包含图片源 Tab、集合 Tab、Blocked Images 子页面。

**交付物**：
- `ViewModels/GalleryViewModel.swift`
- `Views/Settings/GalleryView.swift`
- `Views/Settings/ImageSourceListView.swift`
- `Views/Settings/CollectionListView.swift`
- `Views/Settings/BlockedImagesView.swift`

**参考文档**：`SpotView_Settings_UI_Spec.md` 第4节

**关键规格**：

```
NSFetchedResultsController：3个，分别监听 ImageSource、Collection、WallpaperImage(isBlocked)
图片源列表项：📁 名称（双击改名）+ 路径 + 图片数量 + As Collection toggle + 悬停显示×
集合列表项：🌟/📁 名称（双击改名）+ 图片数量 + 偏好滑块 + 悬停显示× + ⚙️（仅手动集合）
全选复选框：全选/半选/未选，双向联动
删除图片源：直接删除，无确认框
删除集合：弹确认框（文案因类型不同）
删除 folder 集合：必须同步将 ImageSource.useAsCollection 设为 false
Blocked Images：子页面，[恢复]按钮将 isBlocked 设为 false
```

**验收标准**：
- 添加/删除图片源后列表立即更新
- As Collection toggle 与集合列表双向联动
- 全选复选框三种状态正确
- 删除 folder 集合后图片源 toggle 自动关闭
- Blocked Images 恢复功能正常

---

### T15 · DisplaysViewModel + Displays UI

**目标**：实现 Settings Displays 页面。

**交付物**：
- `ViewModels/DisplaysViewModel.swift`
- `Views/Settings/DisplaysView.swift`

**关键规格**：
- 顶部 Avatar 栏：复用 T12 的 `ThumbnailAvatarView` 组件，尺寸改为80px
- Avatar 按物理位置（frame.minX）从左到右排列
- 点击 Avatar → 下方显示该显示器的设置
- 设置内容：Change Interval 下拉（7个选项）
- 热插拔：监听 `NSApplication.didChangeScreenParametersNotification`，自动更新 Avatar 栏
- 每个显示器独立设置，互不影响

**验收标准**：
- Avatar 显示当前壁纸缩略图，实时更新
- 切换时间间隔后调度器立即生效
- 热插拔正确响应

---

### T16 · AdvancedViewModel + Advanced UI

**目标**：实现 Settings Advanced 页面。

**交付物**：
- `ViewModels/AdvancedViewModel.swift`
- `Views/Settings/AdvancedView.swift`

**关键规格**：
- 单滑块控制权重比例：左=集合偏好X%，右=图片评分Y%，X+Y=100%永远成立
- `imageWeightRatio` 是 computed property：`1.0 - collectionWeightRatio`，不是独立存储
- 衰减时间下拉：6个选项（1/6/12/24/48/72小时）
- 恢复默认：弹确认 Alert，确认后重置 collectionWeightRatio=0.7，decayInterval=86400
- Debug 模式权重可视化：`#if DEBUG` 包裹，Release 不显示

**验收标准**：
- 滑块两端数字实时更新，始终加起来等于100%
- 修改设置后调度器下次运行时使用新参数

---

### T17 · About UI

**目标**：实现 Settings About 页面，极简版。

**交付物**：
- `Views/Settings/AboutView.swift`

**关键规格**：
- 应用图标：128×128px，居中
- 应用名称："SpotView"，大字体，居中
- 版本号：从 Bundle 动态读取，格式"Version X.Y.Z"，不硬编码
- 不包含：检查更新、隐私政策、版权文字、任何链接

```swift
let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
```

**验收标准**：显示图标、名称、版本号，版本号从 Bundle 动态读取。

---

### T18 · ImageManagerViewModel + UI

**目标**：实现图片管理器窗口，三列布局，三种视图，快捷键分拣。

**交付物**：
- `ViewModels/ImageManagerViewModel.swift`
- `Views/ImageManager/ImageManagerView.swift`：三列主布局
- `Views/ImageManager/CollectionColumnView.swift`：左列，集合列表，支持拖拽排序
- `Views/ImageManager/ImageGridView.swift`：中列，列表/缩略图/Gallery 三种视图
- `Views/ImageManager/ImageSourceColumnView.swift`：右列，图片源列表
- `Views/ImageManager/GalleryModeView.swift`：Gallery 视图（大图+胶片条）

**参考文档**：`SpotView_ImageManager_UI_Spec.md` 全文

**关键规格**：

```
窗口尺寸：1100×700px，最小900×600px
左列：160px，手动集合列表，显示编号1-9+颜色圆点，支持拖拽排序
中列：自适应，顶部视图切换栏，内容由右列选中的 ImageSource 决定
右列：160px，ImageSource 列表

分页加载：每页200张，滚动到底部触发下一页
快捷键：数字键1-9，仅在窗口获得焦点时生效
Toggle 逻辑：已在集合中→移除；不在集合中→加入
颜色角标：图片右上角，每个集合对应颜色圆点，多集合显示多个圆点
拖拽添加：图片→左列集合
拖拽移除：颜色角标→垃圾桶（垃圾桶仅拖拽时出现）
Gallery视图：大图+底部胶片条，方向键/滚轮/trackpad滑动切换
```

**关键注意事项**：

```swift
// ⚠️ 左列排序独立于 Gallery 页面排序
// 图片管理器使用 managerSortOrder，Gallery 使用 createdAt

// ⚠️ 中列由右列驱动，不由左列驱动
// 点击左列集合不改变中列内容

// ⚠️ 方向键切换图片（Gallery模式），数字键分拣集合（所有模式）
// 两个键盘事件处理逻辑互相独立，不能混淆

// ⚠️ 颜色角标实时更新
// 按快捷键后立即更新对应图片的角标，不重新加载整个列表
```

**验收标准**：
- 三列布局正常显示
- 快捷键正确分拣图片，颜色角标实时更新
- 拖拽添加/移除正常工作
- Gallery 视图大图切换流畅
- 分页加载正常工作

---

## 第五批：集成与收尾

---

### T19 · AppContainer 完整组装

**目标**：完成 AppContainer 的依赖注入，把所有模块连接起来，替换所有占位内容。

**交付物**：
- `App/AppContainer.swift`：完整实现
- `SpotViewApp.swift`：替换占位内容为真实 Panel 和 Settings

**参考**：`SpotView_Tech_Spec.md` 第4.1节

**关键规格**：
- 按依赖顺序创建所有 Repository 和 Service
- 初始化全局共享 displayCardViewModels
- 监听热插拔，增量更新 displayCardViewModels
- 通过 `.environmentObject(container)` 注入所有 View
- 调用 `container.start()` 启动所有后台服务

**验收标准**：
- 应用完整启动，所有功能模块正常工作
- 面板显示真实壁纸缩略图
- Settings 所有页面功能正常

---

### T20 · 端到端测试与边界情况处理

**目标**：验证所有边界情况，修复问题，确保 V1.0 功能完整稳定。

**测试清单**：

| 场景 | 预期行为 |
|------|----------|
| 首次启动（无图片源） | 面板显示空状态，引导用户添加图片源 |
| 添加大文件夹（10000张图片） | 后台扫描，UI 不卡顿，显示"?张图片"→具体数字 |
| 所有图片被屏蔽 | 菜单栏图标显示红色角标，壁纸不切换 |
| 显示器热插拔 | Avatar 栏自动更新，新显示器使用默认间隔 |
| 删除正在显示为壁纸的图片源 | 壁纸保持当前状态，下次调度从其他集合选择 |
| 定期扫描与 FSEvents 同时触发 | 互斥标志生效，不并发 |
| 快速切换 Like/Dislike | rating 正确更新，UI 状态正确 |
| 集合达到上限32个 | 禁用创建和 As Collection，提示用户 |
| 图片管理器分页到末尾 | 正确停止加载，不出现空白 |
| 应用退出 | Core Data 正确保存，无数据丢失 |

**验收标准**：所有测试场景通过，无崩溃，无数据丢失。

---

## 待确认事项

所有问题已确认，无遗留待确认事项。

---

*本文档描述 SpotView V1.0 任务拆分*  
*版本：v1.0 · 更新：2026-03-11*
