# SpotView Settings 窗口 UI 规范

> 本文档专门描述 Settings 窗口的所有页面 UI 结构与交互逻辑。  
> 目标读者：AI 开发者。所有描述均以"无歧义、可直接实现"为标准。

---

## 目录

1. [窗口规格](#1-窗口规格)
2. [Sidebar 导航](#2-sidebar-导航)
3. [General 页面](#3-general-页面)
4. [Gallery 页面](#4-gallery-页面)
5. [Displays 页面](#5-displays-页面)
6. [Advanced 页面](#6-advanced-页面)
7. [About 页面](#7-about-页面)
8. [关键实现注意事项](#8-关键实现注意事项)

---

## 1. 窗口规格

| 属性 | 值 | 常量名 |
|------|----|--------|
| 默认宽度 | 700px | settingsWindowWidth |
| 默认高度 | 500px | settingsWindowHeight |
| 最小宽度 | 600px | settingsWindowMinWidth |
| 最小高度 | 400px | settingsWindowMinHeight |
| 风格 | macOS System Settings 风格 | — |
| 布局 | 左侧 Sidebar + 右侧内容区 | — |

**触发方式**：点击 Panel 底部功能区的 ⚙️ 按钮 → Popover 关闭 → Settings 窗口打开

---

## 2. Sidebar 导航

Sidebar 从上到下包含以下导航项，顺序固定：

```
Settings

⚙️  General
🖼️  Gallery
🖥️  Displays
🔧  Advanced
ℹ️  About
```

- 点击导航项 → 右侧内容区切换对应页面
- 默认选中 General
- 导航项图标使用 SF Symbols

---

## 3. General 页面

General 页面分为三个分组，从上到下：**System / Appearance / Cache**

### 3.1 System 分组

```
System

Launch at login                              [Toggle]
Start SpotView when user logs in system
```

| 属性 | 值 |
|------|----|
| 控件 | Toggle |
| 默认值 | 关 |
| 说明文字 | "Start SpotView when user logs in system" |
| 行为 | 开启后应用随系统登录自动启动，进入后台常驻（Agent 模式） |

### 3.2 Appearance 分组

```
Appearance

Language                              [Setting_BySystem ▼]
Color Scheme              ○ Light    ○ Dark    ● System
```

**Language 设置：**

| 属性 | 值 |
|------|----|
| 控件 | 下拉选择（Picker） |
| 选项 | English / 简体中文 / 跟随系统 |
| 存储值 | "en" / "zh" / "system" |
| 默认值 | 跟随系统 |
| 切换行为 | 保存设置，显示 inline 提示文字，重启后生效 |

**切换语言后的 inline 提示：**
- 位置：Language Picker 正下方
- 样式：次级文字色，11pt
- 文案：`"Language change will take effect after restarting SpotView."`
- 显示条件：选择非"跟随系统"时显示，选择"跟随系统"时隐藏
- 无确认弹窗，无立即重启按钮

**Color Scheme 设置：**

| 属性 | 值 |
|------|----|
| 控件 | 单选按钮组（RadioGroup） |
| 选项 | Light / Dark / System |
| 默认值 | System |
| 切换行为 | 实时生效 |

### 3.3 Cache 分组

```
Cache

缓存位置      ~/Library/Caches/SpotView/          [在 Finder 中显示]
当前大小      128 MB · 2,345 张缩略图
                                                   [清除缓存]
```

| 属性 | 值 |
|------|----|
| 缓存位置 | 只读文本，显示完整路径 |
| 在 Finder 中显示 | 按钮，点击在 Finder 中打开缓存目录 |
| 当前大小 | 动态计算，格式："X MB · Y 张缩略图" |
| 清除缓存按钮 | 点击清空所有缩略图文件，下次需要时自动重新生成 |

**清除缓存交互：**
- 点击 [清除缓存] → 弹出确认 Alert："确定要清除所有缩略图缓存吗？缩略图将在下次需要时自动重新生成，此过程可能需要一些时间。"
- 确认后执行清除，完成后"当前大小"更新为 0

---

## 4. Gallery 页面

Gallery 页面包含两个 Tab + 底部 Others 区域。

### 4.1 页面整体结构

```
┌─────────────────────────────────────────┐
│  [Tab: 图片源]  [Tab: 集合]              │
├─────────────────────────────────────────┤
│                                         │
│  对应 Tab 的内容                         │
│                                         │
├─────────────────────────────────────────┤
│  Others                                 │
│  ┌─────────────────────────────────┐    │
│  │ 🚫  Blocked Images          [>] │    │
│  └─────────────────────────────────┘    │
└─────────────────────────────────────────┘
```

### 4.2 Tab1：图片源

#### 列表项结构

每个图片源渲染为一个列表项：

```
┌─────────────────────────────────────────┐
│ 📁 工作壁纸                         [×] │  ← × 仅悬停时出现
│    /Users/name/Pictures/Work            │
│    156张图片            As Collection ● │
└─────────────────────────────────────────┘
```

| UI 元素 | 说明 |
|---------|------|
| 📁 图标 | 本地文件夹图标，固定 |
| 图片源名称 | 粗体显示，双击进入可编辑状态 |
| 路径 | 次级文字色，小字，显示完整文件夹路径 |
| 图片数量 | 扫描完成后显示"X张图片"；扫描进行中显示"?张图片" |
| As Collection toggle | 右侧 Toggle，控制该图片源是否参与调度 |
| × 按钮 | 鼠标悬停时出现，点击直接删除，无确认框 |

#### 重命名交互

```
双击名称 → 名称变为 TextField（可编辑状态）→ 输入新名称
→ 回车：保存新名称
→ ESC：取消，恢复原名称
→ 点击其他区域：保存新名称
```

#### 顶部全选复选框

位于列表顶部，控制所有图片源的 As Collection 状态：

| 状态 | 显示 | 条件 |
|------|------|------|
| 全选 | ☑（实心勾选） | 所有图片源 As Collection = true |
| 半选 | －（横线） | 部分 true，部分 false |
| 未选 | □（空框） | 所有图片源 As Collection = false |

**双向联动规则：**
- 任意单个 toggle 变化 → 全选复选框状态自动重新计算
- 点击全选复选框（当前为☑或－）→ 所有图片源 As Collection 设为 false
- 点击全选复选框（当前为□）→ 所有图片源 As Collection 设为 true

#### As Collection 联动效果

```
As Collection 切换为 ON：
→ 自动在 Collection 列表创建对应的 📁 folder 集合
→ 集合名称默认与图片源名称相同
→ 集合内容自动同步该图片源的图片

As Collection 切换为 OFF：
→ 弹出确认 Alert："关闭 As Collection 将删除对应的集合「{名称}」，确定吗？"
→ 确认后删除对应 folder 集合
→ 取消后 toggle 恢复 ON 状态
```

#### 右键菜单

鼠标右键点击图片源列表项，弹出：

```
重命名
在 Finder 中显示
手动刷新
─────────────
删除
```

| 菜单项 | 行为 |
|--------|------|
| 重命名 | 等同于双击名称，进入可编辑状态 |
| 在 Finder 中显示 | 调用 NSWorkspace 在 Finder 中打开对应文件夹 |
| 手动刷新 | 立即重新扫描该文件夹，强制全量更新图片列表 |
| 删除 | 直接删除，无确认框（与悬停 × 行为一致） |

#### 底部操作栏

```
                              [+ 添加本地文件夹]
```

点击 [+ 添加本地文件夹]：
1. 弹出系统 NSOpenPanel，仅允许选择文件夹
2. 用户选择文件夹后，创建 ImageSource 记录
3. 后台异步扫描，每批 100 张，扫描期间显示"?张图片"
4. 扫描完成后更新为具体数字
5. 默认 As Collection = false
6. 名称默认使用文件夹名，冲突时自动追加数字后缀（如"工作壁纸 2"）

#### 删除图片源的连锁效果

```
删除图片源：
→ 从列表移除该图片源
→ 数据库中该图片源的所有 WallpaperImage 记录删除
→ 若有对应的 folder 集合，该集合同时删除
→ 若图片存在于手动集合中，从手动集合中移除该图片引用
→ 物理文件不受任何影响
→ 对应缩略图缓存文件自动清理
```

### 4.3 Tab2：集合

#### 列表项结构（🌟 手动集合）

```
┌─────────────────────────────────────────┐
│ 🌟 我的最爱                         [×] │  ← × 仅悬停时出现
│    42张图片 · 来自3个图片源         [⚙️]│
│    偏好 [████████░░░░░░░░] 85           │
└─────────────────────────────────────────┘
```

#### 列表项结构（📁 文件夹集合）

```
┌─────────────────────────────────────────┐
│ 📁 工作壁纸                         [×] │  ← × 仅悬停时出现
│    156张图片                            │
│    偏好 [███████░░░░░░░░░] 75           │
└─────────────────────────────────────────┘
```

| UI 元素 | 🌟 手动集合 | 📁 文件夹集合 |
|---------|------------|--------------|
| 图标 | 🌟 | 📁 |
| 名称 | 双击可编辑 | 双击可编辑 |
| 图片数量 | "X张图片 · 来自Y个图片源" | "X张图片" |
| ⚙️ 按钮 | 显示，点击打开图片管理器 | 不显示 |
| × 按钮 | 悬停时显示 | 悬停时显示 |
| 偏好滑块 | 可拖动（1-100） | 可拖动（1-100） |

**"来自Y个图片源"**：动态计算，Core Data 聚合查询，图片源删除后自动更新。

#### 排序规则

按 `createdAt` 倒序排列，**新创建的集合在最上方**。固定排序，不支持手动拖拽调整集合顺序（注意：图片管理器内的集合排序支持拖拽，此处不支持）。

#### 重命名交互

与图片源重命名完全一致：双击名称 → 可编辑 → 回车/点击其他区域保存 → ESC 取消

#### 删除集合交互

**🌟 手动集合删除：**
```
点击 × → 弹出确认 Alert：
"确定要删除集合「{名称}」吗？
此操作不可撤销，集合内的图片引用关系将被清除，但图片文件不会被删除。"
→ 确认：删除集合及所有图片引用关系
→ 取消：无操作
```

**📁 文件夹集合删除：**
```
点击 × → 弹出确认 Alert：
"确定要将「{名称}」从集合中移除吗？
图片源的数据将保留，你仍可在图片源列表中找到它。"
→ 确认：删除集合 + 将对应 ImageSource 的 useAsCollection 设为 false
→ 取消：无操作
```

⚠️ **关键联动**：删除 📁 文件夹集合时，**必须**同时将对应 ImageSource 的 `useAsCollection` 设为 false，确保图片源列表的 toggle 状态与集合列表保持一致。这是容易被遗漏的双向同步逻辑。

#### 偏好滑块

- 范围：1-100
- 默认值：50
- 拖动时实时更新 `preferenceLevel`，立即影响调度算法
- 滑块右侧显示当前数值

#### 顶部操作栏

```
集合                              [+ 创建]
```

点击 [+ 创建]：
1. 在列表顶部插入新条目（新的在最前）
2. 名称默认为"新建集合"，自动进入可编辑状态
3. 用户输入名称后回车确认
4. 创建空的 🌟 手动集合，preferenceLevel = 50

### 4.4 Others 区域

位于 Gallery 页面底部，Tab 内容区域下方，固定显示：

```
Others
┌─────────────────────────────────────────┐
│ 🚫  Blocked Images                  [>] │
└─────────────────────────────────────────┘
```

点击整行 → 导航到 Blocked Images 子页面

#### Blocked Images 子页面

```
← Gallery    Blocked Images

┌──────────────────────────────────────────┐
│ [缩略图] 文件名.jpg                [恢复] │
│          /Users/.../文件名.jpg           │
│          图片源：工作壁纸                 │
├──────────────────────────────────────────┤
│ [缩略图] 另一张.png               [恢复] │
│          /Users/.../另一张.png           │
│          图片源：个人收藏                 │
└──────────────────────────────────────────┘

空状态：
"没有被屏蔽的图片"
```

| UI 元素 | 说明 |
|---------|------|
| 返回按钮 | "← Gallery"，点击返回 Gallery 页面 |
| 缩略图 | thumbnail 尺寸缩略图 |
| 文件名 | 图片文件名 |
| 文件路径 | 次级文字色，小字 |
| 图片源 | 所属 ImageSource 名称 |
| [恢复] 按钮 | 点击将 isBlocked 设为 false，该行从列表移除，图片重新参与调度 |

---

## 5. Displays 页面

### 5.1 页面整体结构

```
┌─────────────────────────────────────────┐
│ Displays                                │
├─────────────────────────────────────────┤
│                                         │
│  ┌──────┐   ┌──────┐   ┌──────┐        │
│  │ 壁纸 │   │ 壁纸 │   │ 壁纸 │        │  ← 显示器 Avatar 栏
│  └──────┘   └──────┘   └──────┘        │
│   主屏        Dell        LG            │
│                                         │
├─────────────────────────────────────────┤
│                                         │
│  当前选中显示器的设置内容                 │
│                                         │
└─────────────────────────────────────────┘
```

### 5.2 显示器 Avatar 组件

**复用 Panel 的正方形容器组件**，尺寸缩小版本：

| 属性 | 值 | 说明 |
|------|----|------|
| 容器尺寸 | 80×80px（displaysAvatarSize） | 正方形，与 Panel 同款组件 |
| 三层结构 | 正方形容器 → 显示器边框 → 壁纸 | 完全复用 Panel 逻辑 |
| 宽高比阈值 | 0.5 ~ 2.0（aspectFit / aspectFill） | 完全复用 Panel 逻辑 |
| 边框粗细 | 3px（thumbnailBorderThickness） | 与 Panel 一致 |
| 实时镜像 | ✓ | 壁纸切换后立即更新，与 Panel 逻辑一致 |
| Avatar 下方 | 显示器名称（居中，11pt） | 不显示图片详细信息 |
| 操作按钮 | 无 | 不需要 🔄❤️👎🚫 按钮 |

**排列方式：**
- 按显示器物理位置从左到右排列
- 使用 `NSScreen.screens` 获取并排序
- 热插拔时自动更新：新接入显示器自动添加 Avatar，断开的自动移除

**选中状态：**
- 点击某个 Avatar → 该 Avatar 高亮（边框或背景色变化），下方显示该显示器的设置
- 默认选中第一个（主显示器）

### 5.3 设置内容区域（V1.0 仅时间间隔）

```
Change Interval                    [Every Hour ▼]
```

**下拉选项（按顺序）：**

| 选项 | 时间间隔（秒） |
|------|--------------|
| Every 5 Seconds | 5 |
| Every Minute | 60 |
| Every 5 Minutes | 300 |
| Every 15 Minutes | 900 |
| Every 30 Minutes | 1800 |
| Every Hour | 3600（默认） |
| Every Day | 86400 |

**行为规则：**
- 每个显示器完全独立，修改一个不影响其他显示器
- 修改立即生效，不需要确认
- 热插拔新接入的显示器默认 Every Hour
- 设置保存在 DisplaySetting 实体中，以 NSScreen 唯一标识符为 key

---

## 6. Advanced 页面

### 6.1 页面整体结构

```
┌─────────────────────────────────────────┐
│ Advanced                                │
├─────────────────────────────────────────┤
│                                         │
│  Scheduling Weight                      │
│                                         │
│  集合偏好                      图片评分  │
│  70%  ←──────────────|──────────→ 30%  │
│                                         │
│  最近使用衰减时间          [24小时 ▼]   │
│                                         │
├─────────────────────────────────────────┤
│                        [恢复默认设置]   │
└─────────────────────────────────────────┘
```

### 6.2 权重滑块

**单滑块设计，两端标签实时更新：**

```
集合偏好                            图片评分
X%   ←──────────────|──────────→   Y%
```

| 属性 | 值 |
|------|----|
| 控件 | 单个 Slider |
| 范围 | 0% ~ 100% |
| 默认值 | 70%（集合）/ 30%（图片） |
| 左侧标签 | "集合偏好 X%" — 实时更新 |
| 右侧标签 | "图片评分 Y%" — 实时更新，Y = 100 - X |
| 约束 | X + Y = 100%，永远成立，不可能出现逻辑错误 |
| 生效时机 | 拖动完成后（onEditingChanged）更新设置，避免频繁写入 |

### 6.3 衰减时间下拉

```
最近使用衰减时间          [24小时 ▼]
```

| 选项 |
|------|
| 1小时 |
| 6小时 |
| 12小时 |
| 24小时（默认） |
| 48小时 |
| 72小时 |

修改立即生效，影响调度算法中的最近使用惩罚计算。

### 6.4 恢复默认设置

```
                        [恢复默认设置]
```

- 点击 → 弹出确认 Alert："确定要恢复默认设置吗？权重比例将恢复为 70%/30%，衰减时间恢复为 24 小时。"
- 确认后：集合权重 70%，图片权重 30%，衰减时间 24 小时
- UI 同步更新

### 6.5 Debug 模式（正式版隐藏）

以下内容仅在 Debug 编译模式下显示，Release 版本完全隐藏：

```swift
#if DEBUG
// 权重预览可视化条形图
集合权重 ████████████░░░░ 70%
图片权重 ████░░░░░░░░░░░░ 30%
#endif
```

---

## 7. About 页面

### 7.1 页面结构

```
┌─────────────────────────────────────────┐
│ About                                   │
├─────────────────────────────────────────┤
│                                         │
│                                         │
│           [SpotView 应用图标]            │
│                                         │
│              SpotView                   │
│            Version 1.0.0               │
│                                         │
│                                         │
└─────────────────────────────────────────┘
```

| UI 元素 | 规格 | 说明 |
|---------|------|------|
| 应用图标 | 128×128px，居中 | 使用正式应用图标 |
| 应用名称 | 大字，居中 | "SpotView" |
| 版本号 | 次级文字色，居中 | 从 Bundle 动态读取：`Bundle.main.infoDictionary?["CFBundleShortVersionString"]` |

**版本号格式：** "Version X.Y.Z"，不硬编码，每次构建自动更新。

**V1.0 不包含：** 检查更新、隐私政策、用户协议、反馈入口、版权文字。

---

## 8. 关键实现注意事项

### ⚠️ 注意事项 1：As Collection toggle 与集合列表的双向同步

这是 Gallery 页面最容易出错的地方。

```swift
// ✅ 正确：toggle 变化时，集合列表必须同步更新
func toggleAsCollection(for imageSource: ImageSource) {
    if imageSource.useAsCollection {
        // 关闭：删除对应的 folder 集合
        deleteLinkedCollection(for: imageSource)
        imageSource.useAsCollection = false
    } else {
        // 开启：创建对应的 folder 集合
        createFolderCollection(for: imageSource)
        imageSource.useAsCollection = true
    }
    // 同时更新全选复选框状态
    updateSelectAllState()
}

// ✅ 正确：删除 folder 集合时，必须同时更新 ImageSource
func deleteFolderCollection(_ collection: Collection) {
    collection.sourceImageSource?.useAsCollection = false  // 必须同步
    deleteCollection(collection)
}

// ❌ 错误：只删除集合，不更新 ImageSource 的 useAsCollection
// 导致图片源列表 toggle 仍然显示 ON，但集合已不存在
```

### ⚠️ 注意事项 2：扫描进行中的状态管理

```swift
// ✅ 正确：扫描状态独立管理
class ImageSourceViewModel: ObservableObject {
    @Published var imageCount: Int? = nil  // nil = 扫描中，有值 = 扫描完成

    var displayCount: String {
        if let count = imageCount {
            return "\(count)张图片"
        } else {
            return "?张图片"  // 扫描进行中
        }
    }
}
```

### ⚠️ 注意事项 3：Displays 页面的 Avatar 实时更新

Displays 页面的显示器 Avatar 与 Panel 使用同一套实时镜像机制：

```swift
// ✅ 正确：Displays 页面也必须监听 .wallpaperDidChange 通知
// 壁纸切换后，Displays 页面的 Avatar 缩略图也需要立即更新
// 不能只更新 Panel，忽略 Displays 页面
```

### ⚠️ 注意事项 4：集合排序

Gallery Tab2 的集合列表按 `createdAt` 倒序排列，**不支持**用户手动拖拽排序。图片管理器内的集合排序（快捷键 1-9 的顺序）**支持**拖拽，这是两个不同的排序场景，不要混淆。

### ⚠️ 注意事项 5：Advanced 页面权重滑块的写入时机

```swift
// ✅ 正确：拖动完成后写入，避免频繁更新 Core Data
Slider(value: $collectionWeight, in: 0...1)
    .onEditingChanged { editing in
        if !editing {
            // 拖动完成，写入设置
            saveWeightSettings()
        }
    }

// ❌ 错误：每次值变化都写入
// onChange(of: collectionWeight) { _ in saveWeightSettings() }
// 这会在拖动过程中频繁触发 Core Data 写入，影响性能
```

---

*本文档描述 SpotView V1.0 Settings 窗口 UI 规范*  
*版本：v1.0 · 更新：2026-03-11*

---

## 设计变更记录（2026-12-23）

以下内容已覆盖上文早期版本对应描述，以本节为准：

1. **窗口外观与缩放**：
   - 通过底层 `NSWindow` 配置隐藏原生 `"SpotView Settings"` 标题栏与侧边栏折叠按钮（`titleVisibility = .hidden`、`titlebarAppearsTransparent = true`、`fullSizeContentView`、`toolbar = nil`）。
   - 窗口支持自由拖拽边缘缩放（`resizable` + `minSize`）。
   - 右侧仅保留单条 `52pt` 无分割线标题栏，与左侧交通灯垂直居中对齐。
2. **Sidebar 导航**：
   - 左侧交通灯下方显示加粗 `Settings` 大标题（`20pt bold`）。
   - 使用简洁的蓝色线性 SF Symbol（选中态为实心圆角蓝色高亮条 + 反白图标与文字）。
   - `Advanced` 与 `About` 之间保留额外留白间距。
3. **General 页面**：
   - 采用原生 macOS `.formStyle(.grouped)` 分组卡片。
   - `Color Scheme` 使用横排单选按钮（`Light` / `Dark` / `System`）。
   - **Cache 目录支持自定义**：提供 `Choose…` / `更改…` 选择文件夹、`Reset` / `恢复默认` 恢复默认路径（`~/Library/Caches/SpotView/`）以及 `Show in Finder`。读写缓存统一以 `ThumbnailService.shared` 为唯一来源。
4. **Gallery 页面**：
   - 顶部 Tab 切换由分段控制器改为**左对齐下划线 Tab 栏**（蓝色高亮文字 + `2pt` 滑动底部指示线）。
   - `Collections` 列表中每个条目的删除按钮改为系统壁纸风格紧凑圆形 `xmark.circle.fill`，紧跟集合名称右侧，**默认隐藏、鼠标悬停到条目时平滑淡入**。
   - `Collections` 顶部创建按钮仅保留单个 `+ Create` / `+ 创建`。
