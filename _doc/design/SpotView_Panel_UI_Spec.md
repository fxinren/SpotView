# SpotView 菜单栏面板 UI 规范

> 本文档专门描述菜单栏面板（Popover）的 UI 结构与交互逻辑。  
> 目标读者：AI 开发者。所有描述均以"无歧义、可直接实现"为标准。

---

## 目录

1. [面板整体结构](#1-面板整体结构)
2. [区域一：显示器卡片](#2-区域一显示器卡片)
3. [多显示器时的行为](#3-多显示器时的行为)
4. [区域二：底部功能区](#4-区域二底部功能区)
5. [面板整体行为](#5-面板整体行为)
6. [数据与 UI 的绑定关系](#6-数据与-ui-的绑定关系)
7. [已确认的设计细节](#7-已确认的设计细节)
8. [缩略图实时镜像机制](#8-缩略图实时镜像机制)
9. [关键实现注意事项](#9-关键实现注意事项)

---

## 1. 面板整体结构

面板由 **2个独立区域** 组成，垂直排列：

```
┌─────────────────────────────────────┐
│                                     │
│         区域一：显示器卡片           │  ← 高度可变（折叠/展开）
│                                     │
├─────────────────────────────────────┤
│         区域二：底部功能区           │  ← 高度固定
└─────────────────────────────────────┘
```

- **区域一** 高度随折叠/展开状态动态变化
- **区域二** 高度固定，始终显示在面板底部
- 面板总宽度：**380px**（固定）

---

## 2. 区域一：显示器卡片

### 2.1 核心概念

区域一是一个**完整的联动单元**，内部所有内容（缩略图、显示器名称、图片详细信息）始终描述的是**同一个显示器及其当前壁纸**。

三者关系：
- 缩略图 = 该显示器当前壁纸的预览
- 显示器名称 = 说明这张缩略图属于哪个显示器
- 图片详细信息 = 该缩略图对应壁纸的元数据

**绝对不能**将三者割裂理解为三个独立区域。它们是一个整体，描述同一份数据。

### 2.2 区域一的内部布局

区域一内部水平分为**左列**和**右列**：

```
┌─────────────────────────────────────┐
│  ┌───────────────────────┐  ┌────┐  │
│  │                       │  │ 🔄 │  │
│  │      左列             │  ├────┤  │
│  │  （缩略图 + 信息）     │  │ ❤️ │  │
│  │                       │  ├────┤  │
│  │                       │  │ 👎 │  │
│  │                       │  ├────┤  │
│  │                       │  │ 🚫 │  │
│  └───────────────────────┘  └────┘  │
└─────────────────────────────────────┘
```

- **左列**：占据主要宽度，包含缩略图和文字信息，垂直排列
- **右列**：固定 30px 宽，包含 4 个操作按钮，垂直排列，始终可见
- 右列按钮始终作用于**当前左列正在显示的那个显示器的壁纸**

### 2.3 左列的内部结构

左列从上到下包含三层，**前两层始终可见，第三层默认折叠**：

```
左列
├── 第一层：显示器 Avatar（始终可见）
├── 第二层：标识行（始终可见）
└── 第三层：图片详细信息（默认折叠，点击展开）
```

---

### 2.4 第一层：显示器 Avatar

#### 设计意图

缩略图不是普通的图片预览框。它的设计意图是**模拟一台显示器的外观**，让用户直觉上理解"这就是我的显示器，里面显示的是当前壁纸"。

#### 三层结构

显示器 Avatar 由三层嵌套组成，从外到内：

```
┌─────────────────────────────┐
│                             │  ← 第一层：正方形容器（220×220px）
│                             │    颜色 = 面板背景色
│   ┌─────────────────────┐   │
│   │                     │   │  ← 第二层：显示器边框
│   │  ┌───────────────┐  │   │    直角矩形，3px，深灰色
│   │  │               │  │   │    尺寸按显示器真实宽高比计算
│   │  │   壁纸内容    │  │   │  ← 第三层：壁纸渲染区域
│   │  │               │  │   │    填满边框内部区域
│   │  └───────────────┘  │   │
│   │                     │   │
│   └─────────────────────┘   │
│                             │
└─────────────────────────────┘
```

**三层关系说明：**
- 第一层（正方形容器）：固定 220×220px，颜色与面板背景色一致，不是黑色
- 第二层（显示器边框）：在正方形容器内居中，尺寸由显示器宽高比决定，直角矩形，边框粗细 3px，深灰色
- 第三层（壁纸）：填满边框内部区域

**绝对不能**将正方形容器的背景色设为黑色。

#### 显示器边框尺寸计算规则

```swift
let containerSize: CGFloat = 220  // thumbnailContainerSize

func calculateBorderSize(screen: NSScreen, containerSize: CGFloat) -> CGSize {
    let ratio = screen.frame.width / screen.frame.height

    if ratio >= 0.5 && ratio <= 2.0 {
        // aspectFit：常规比例，真实比例最大化呈现
        if ratio >= 1.0 {
            return CGSize(width: containerSize, height: containerSize / ratio)
            // 示例：16:9 → CGSize(width: 220, height: 123.75)
        } else {
            return CGSize(width: containerSize * ratio, height: containerSize)
            // 示例：9:16 → CGSize(width: 123.75, height: 220)
        }
    } else {
        // aspectFill：极端比例，裁剪填满整个正方形容器
        return CGSize(width: containerSize, height: containerSize)
    }
}
```

**比例阈值说明：**

| 宽高比范围 | 策略 | 覆盖场景 |
|-----------|------|----------|
| 0.5 ~ 2.0 | aspectFit，真实比例 | 16:9、16:10、4:3、9:16 所有主流显示器 |
| < 0.5 或 > 2.0 | aspectFill，裁剪填充 | 21:9、32:9 超宽屏等极端比例 |

#### 代码常量

```swift
static let thumbnailContainerSize: CGFloat = 220
static let thumbnailBorderThickness: CGFloat = 3
static let thumbnailAspectRatioMin: CGFloat = 0.5
static let thumbnailAspectRatioMax: CGFloat = 2.0
```

#### 加载状态

| 状态 | 第三层显示内容 |
|------|--------------|
| 加载中 | 灰色占位块 + ProgressView 居中 |
| 加载完成 | 壁纸缩略图 |
| 加载失败 | 灰色占位块 + SF Symbol `photo.slash` 居中 |
| 空状态（无图片源） | 灰色占位块 + SF Symbol `rectangle.dashed` 居中 |

---

### 2.5 第二层：标识行

#### 布局

```
┌──────────────────────────────────────┐
│  Internal Display              [▼]   │
└──────────────────────────────────────┘
```

- 左侧：显示器名称
- 右侧：展开/折叠箭头（折叠：`chevron.down`，展开：`chevron.up`）
- 整行可点击，触发展开/折叠

#### 样式规格

| 属性 | 值 |
|------|----|
| 字体大小 | 11pt |
| 字体粗细 | Regular |
| 字体颜色 | 系统次级文字色 |

**默认状态下只显示显示器名称和箭头，不显示任何其他信息。**

---

### 2.6 第三层：图片详细信息（可展开）

#### 展开/折叠行为

- 点击标识行 → 切换展开/折叠
- 折叠时：完全不渲染，面板高度缩小
- 展开时：从标识行下方展开
- 动画：`withAnimation(.easeInOut)`

#### 展示内容

| 顺序 | 字段 | 数据来源 | 无数据时 |
|------|------|----------|----------|
| 1 | 文件路径 | WallpaperImage.url | 不显示此行 |
| 2 | 分辨率 | WallpaperImage.resolution | 不显示此行 |
| 3 | 拍摄日期 | EXIF DateTimeOriginal | 不显示此行 |
| 4 | 地理位置 | EXIF GPS | 不显示此行 |

文件路径行：点击复制到剪贴板，显示"已复制"反馈。

#### 面板最大高度

展开后面板有最大高度限制，超出后第三层内部滚动。

---

### 2.7 右列：操作按钮组

| 顺序 | 图标 | 操作 | 作用对象 |
|------|------|------|----------|
| 1 | 🔄 | 刷新 | 当前显示器，立即切换壁纸 |
| 2 | ❤️ | Like | 当前壁纸图片（全局） |
| 3 | 👎 | Dislike | 当前壁纸图片（全局） |
| 4 | 🚫 | 屏蔽 | 当前壁纸图片（全局） |

#### 按钮视觉状态

| 状态 | ❤️ | 👎 |
|------|----|----|
| 未评价（rating = 0） | 灰色，无填充 | 灰色，无填充 |
| 已 Like（rating > 0） | **红色，有填充背景** | 灰色，无填充 |
| 已 Dislike（rating < 0） | 灰色，无填充 | **橙色，有填充背景** |

#### 🚫 屏蔽操作交互流程

```
点击 🚫
→ Popover 保持打开（不关闭）
→ Alert 在 Popover 上方弹出
→ 用户点击"确认屏蔽" → isBlocked = true，执行屏蔽
→ 用户点击"取消" → Alert 关闭，Popover 保持，无任何操作
```

Alert 文案：
- 标题："屏蔽这张图片？"
- 正文："屏蔽后它将不再作为壁纸显示，你可以在 Gallery 页面的 Blocked Images 中恢复它。"
- 按钮："取消"（cancel）/ "确认屏蔽"（destructive）

**实现方式：**
```swift
// ViewModel 层
class DisplayCardViewModel: ObservableObject {
    @Published var showBlockAlert: Bool = false

    func requestBlock() {
        showBlockAlert = true  // 触发 Alert 显示，不关闭 Popover
    }

    func confirmBlock() {
        guard let image = currentWallpaper else { return }
        wallpaperImageRepo.setBlocked(image, blocked: true)
        showBlockAlert = false
    }
}

// View 层
.alert("屏蔽这张图片？", isPresented: $viewModel.showBlockAlert) {
    Button("取消", role: .cancel) { }
    Button("确认屏蔽", role: .destructive) {
        viewModel.confirmBlock()
    }
} message: {
    Text("屏蔽后它将不再作为壁纸显示，你可以在 Gallery 页面的 Blocked Images 中恢复它。")
}
```

---

## 3. 多显示器时的行为

### 3.1 分页滑动机制

```
[● ○ ○]  ← 页码指示器，当前第1页（共3个显示器）
```

- 每一页 = 一个显示器的完整卡片
- 单显示器时：**完全不渲染**页码指示器，不占空间
- 多显示器时：底部显示页码指示器

### 3.2 切换时的联动行为

**随切换变化：**
- 缩略图、显示器名称、图片详细信息、❤️👎 按钮状态

**不随切换变化：**
- 展开/折叠状态（面板级别，全局保持）
- 右列按钮布局
- 区域二

### 3.3 右列按钮不参与滑动动画

```swift
// ✅ 正确布局结构
HStack {
    TabView(selection: $currentPage) {
        ForEach(screens) { screen in
            DisplayCardLeftColumn(screen: screen)
        }
    }
    .tabViewStyle(.page(indexDisplayMode: .never))

    // 右列固定，不在 TabView 内
    ButtonColumn(currentScreen: screens[currentPage])
}
```

---

## 4. 区域二：底部功能区

```
┌─────────────────────────────────────┐
│                          [⚙️]  [⏻]  │
└─────────────────────────────────────┘
```

| 按钮 | 行为 |
|------|------|
| ⚙️ 设置 | 打开设置窗口，Popover 同时关闭 |
| ⏻ 退出 | 退出应用 |

---

## 5. 面板整体行为

| 操作 | 行为 |
|------|------|
| 点击菜单栏图标 | 弹出 Popover |
| 点击 Popover 以外区域 | Popover 自动关闭 |
| 点击 ⚙️ | 打开设置窗口，Popover 关闭 |
| 点击 🚫 | Popover 保持打开，Alert 弹出 |
| 点击 ⏻ | 退出应用 |

### isExpanded 状态

- 面板级别的全局状态，不随显示器切换重置
- **不持久化**，每次打开 Panel 默认折叠
- 关闭 Panel 后重新打开，始终从折叠状态开始

### Popover 弹出方向

固定向下弹出。

---

## 6. 数据与 UI 的绑定关系

| UI 元素 | 数据来源 |
|---------|----------|
| 缩略图内容 | WallpaperImage.thumbnailPath（medium，220×220px） |
| 显示器名称 | NSScreen.localizedName |
| 文件路径 | WallpaperImage.url.path |
| 分辨率 | WallpaperImage.resolution |
| 拍摄日期 | EXIF DateTimeOriginal |
| 地理位置 | EXIF GPS → CLGeocoder 反解 |
| ❤️ 激活状态 | WallpaperImage.rating > 0 |
| 👎 激活状态 | WallpaperImage.rating < 0 |
| 页码指示器 | NSScreen.screens.count > 1 时显示 |

---

## 7. 已确认的设计细节

| 编号 | 设计项 | 确认内容 |
|------|--------|----------|
| D1 | 🚫 屏蔽操作 | Popover 保持打开，Alert 在 Popover 上方弹出 |
| D2 | 🔄 刷新后缩略图更新 | 壁纸切换完成后立即自动更新 |
| D3 | ❤️ Like 激活色 | 固定红色 |
| D4 | 👎 Dislike 激活色 | 固定橙色 |
| D5 | 单显示器页码指示器 | 完全不渲染 |
| D6 | 图片信息展开后面板高度 | 最大高度限制，超出内部滚动 |
| D7 | Popover 弹出方向 | 固定向下 |
| D8 | isExpanded 持久化 | 不持久化，每次打开默认折叠 |

---

## 8. 缩略图实时镜像机制

### 8.1 核心概念

缩略图永远反映各显示器**此刻**实际正在显示的壁纸，任何时刻发生变化都立即更新。

**错误理解**：面板打开时读取一次，之后不再更新。
**正确理解**：持续监听，任何变化立即反映。

### 8.2 需要实时响应的所有场景

| 场景 | 触发源 |
|------|--------|
| 用户点击 🔄 | 用户操作 |
| 调度器定时切换 | 内部定时器 |
| 面板打开期间壁纸自动切换 | 内部定时器 |
| 用户滑动到其他显示器页 | 用户操作（显示该显示器此刻最新壁纸） |

### 8.3 典型场景时间线

```
t=0:00  用户打开面板
        显示器A壁纸 = 图片X，显示器B壁纸 = 图片P

t=0:05  用户滑动到显示器B → 缩略图显示图片P

t=10:00 调度器触发，显示器A壁纸切换为图片Y
        → 面板仍然打开
        → 显示器A缩略图立即更新为图片Y

t=12:00 调度器触发，显示器B壁纸切换为图片Q
        → 显示器B缩略图在后台立即更新

t=15:00 用户滑动到显示器B → 看到图片Q（不是图片P）
```

### 8.4 正确的数据流设计

```swift
// ✅ 正确：持续监听
class PanelViewModel: ObservableObject {
    @Published var displayCards: [DisplayCardViewModel] = []

    init() {
        setupDisplayCards()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(wallpaperDidChange(_:)),
            name: .wallpaperDidChange,
            object: nil
        )
    }

    @objc func wallpaperDidChange(_ notification: Notification) {
        guard
            let screen = notification.userInfo?["screen"] as? NSScreen,
            let image = notification.userInfo?["wallpaperImage"] as? WallpaperImage
        else { return }

        DispatchQueue.main.async {
            self.displayCards
                .first(where: { $0.screen == screen })?
                .updateWallpaper(image)
        }
    }
}

// ❌ 错误：只在初始化时加载一次
```

### 8.5 壁纸切换通知规范

```swift
// 调度器切换壁纸完成后，必须立即发送：
NotificationCenter.default.post(
    name: .wallpaperDidChange,
    object: nil,
    userInfo: [
        "screen": targetScreen,
        "wallpaperImage": newWallpaper
    ]
)
// 必须在主线程发送
```

---

## 9. 关键实现注意事项

### ⚠️ 注意事项 1：三层内容是一个整体

```swift
// ✅ 正确：单一 ViewModel 驱动整个卡片
DisplayCardView(viewModel: DisplayCardViewModel(screen: currentScreen))

// ❌ 错误：三层各自管理数据
CoverImageView(image: someImage)
DisplayNameView(display: someDisplay)
ImageInfoView(info: someInfo)
```

### ⚠️ 注意事项 2：多显示器切换时数据整体切换

```swift
// ✅ 正确：切换的是整个 DisplayCardViewModel
TabView(selection: $currentPage) {
    ForEach(Array(viewModel.displayCards.enumerated()), id: \.offset) { index, card in
        DisplayCardLeftColumn(viewModel: card)
            .tag(index)
    }
}

// ❌ 错误：缩略图和名称分别响应滑动
```

### ⚠️ 注意事项 3：右列按钮不参与滑动动画

右列 ButtonColumn 必须在 TabView 外部，不随滑动移动。

### ⚠️ 注意事项 4：展开/折叠状态是面板级别

```swift
// ✅ 正确：面板级别
@State private var isExpanded: Bool = false

// ❌ 错误：每个 DisplayCardView 自己管理
// 切换显示器时展开状态会重置
```

### ⚠️ 注意事项 5：DisplayCardViewModel 的生命周期

```swift
class DisplayCardViewModel: ObservableObject {
    init() {
        NotificationCenter.default.addObserver(...)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)  // 必须移除，防止内存泄露
    }
}
```

### ⚠️ 注意事项 6：🚫 屏蔽操作不关闭 Popover

```swift
// ✅ 正确：ViewModel 只设置 showBlockAlert，不关闭 Popover
func requestBlock() {
    showBlockAlert = true
}

// ❌ 错误：关闭 Popover 再弹 Alert
// 体验极差，用户取消后需要重新打开面板
```

---

*本文档描述 SpotView V1.0 菜单栏面板 UI 规范*  
*版本：v2.0 · 更新：2026-03-11*

---

## 10. SF Symbols 图标清单

所有使用的 SF Symbol 名称，统一在此定义，不得在代码中使用其他图标。

```
# 菜单栏图标
photo.tv                                菜单栏常驻图标

# Sidebar 导航
gearshape                               General
photo.on.rectangle.angled               Gallery
display.2                               Displays
gearshape.2                             Advanced
person.crop.circle.badge.questionmark   About

# Panel 底部功能区
gearshape.fill                          设置按钮
power                                   退出按钮

# Panel 操作按钮
arrow.clockwise                         刷新（🔄）
heart                                   Like 未激活
heart.fill                              Like 已激活（固定红色）
hand.thumbsdown                         Dislike 未激活
hand.thumbsdown.fill                    Dislike 已激活（固定橙色）
nosign                                  屏蔽（🚫）

# DisplayCardView 展开/折叠
chevron.down                            折叠状态
chevron.up                              展开状态

# 集合图标
photo.stack                             手动集合（原 star.fill）
folder                                  文件夹集合（原 folder.fill）

# 缩略图加载状态
photo.slash                             加载失败
rectangle.dashed                        空状态（无图片源）
```

---

## 11. 设计变更记录（2026-12-23）

以下内容已覆盖上文早期版本对应描述，以本节为准：

1. **缩略图区域布局**：
   - 无边框直角大图（16:10 比例），铺满面板内容宽度。
   - **不放置**左右切换箭头按钮（避免与右上角操作按钮重叠）。
   - 切换显示器统一通过 **Trackpad 双指水平滑动** 与 **鼠标滚轮上下滚动** 触发（`NSEvent.addLocalMonitorForEvents`）。
2. **操作按钮位置**：
   - 刷新 / 喜欢 / 不喜欢 / 屏蔽 4 个按钮垂直叠加悬浮在缩略图**右上角**（半透明深色圆形按钮）。
   - 固定在缩略图视口上，不随图片滑动。
3. **滑动区与信息区解耦**：
   - 横向整页滑动（始终对齐整数页，不会停在一半）**仅作用于缩略图本身**。
   - 下方显示器名称、展开箭头和详情区（`DisplayInfoView`）固定在原地，切换显示器时原地更新内容。
   - 启动时主动读取系统当前桌面壁纸（未入库时自动降级读取原图预览与元数据）。
4. **展开详情区**：
   - 显示 **路径**（中间省略，点击复制）、**分辨率**、**文件大小**，以及底部的 **调度状态（绿色“调度中”/灰色“已暂停”）+ 实时倒计时（如 `3m 44s`）**。
   - 面板高度严格自适应内容，展开/收起平滑过渡。
5. **底部按钮栏**：
   - 使用线性 `gearshape` 与 `power` 图标；点击设置齿轮图标时**立即隐藏 Panel 弹窗**再打开 Settings 窗口。
