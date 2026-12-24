# SpotView PRD v3.1

> macOS 桌面壁纸管理应用 · 完整产品需求文档  
> 文档版本：v3.1 · 最后更新：2026-03-11 · 状态：UI讨论确认版

---

## 目录

1. [产品概述](#1-产品概述)
2. [系统架构](#2-系统架构)
3. [数据模型设计](#3-数据模型设计)
4. [核心功能模块](#4-核心功能模块)
5. [UI 设计规范概览](#5-ui-设计规范概览)
6. [设置项详细设计](#6-设置项详细设计)
7. [边界情况与异常处理](#7-边界情况与异常处理)
8. [缓存管理](#8-缓存管理)
9. [本地化支持](#9-本地化支持)
10. [性能要求](#10-性能要求)
11. [代码常量定义](#11-代码常量定义)
12. [版本规划](#12-版本规划)
13. [待确认 / 后续观察事项](#13-待确认--后续观察事项)
14. [术语表](#14-术语表)

---

## 1. 产品概述

### 1.1 产品定位

SpotView 是一款专注于 macOS 平台的桌面壁纸管理应用，以菜单栏工具（Menu Bar App）的形式存在，常驻后台运行。用户无需主动打开应用，壁纸即可按照设定的策略自动切换，提供优雅、低干扰的壁纸管理体验。

### 1.2 设计理念

- **简洁优雅**：最小化用户界面，所有日常操作集中在菜单栏面板，不打扰用户正常工作
- **智能调度**：基于双层权重的调度算法，让用户喜爱的壁纸更频繁出现
- **灵活扩展**：V1.0 支持本地文件夹图片源，V1.1 扩展支持云端 API
- **多显示器友好**：完美支持多显示器环境，每个显示器独立调度壁纸

### 1.3 版本规划概览

| 版本 | 核心功能 | 状态 |
|------|----------|------|
| V1.0 (MVP) | 本地文件夹管理、集合、双层权重调度、多显示器、Like/Dislike/屏蔽 | **当前文档范围** |
| V1.1 | Cloud API、图片 Story、历史记录、配置导入导出、屏蔽列表管理、数据库管理、日志级别、开发者模式 | 规划中 |
| V1.2 | 智能推荐、全屏预览、定时任务、全局快捷键 | 规划中 |

---

## 2. 系统架构

### 2.1 应用形态

SpotView 以 Agent 模式运行，默认不在 Dock 显示图标，仅在菜单栏显示图标。应用常驻后台，负责定时触发壁纸切换调度。

### 2.2 双版本兼容策略

| macOS 版本 | 实现方式 | 特点 |
|------------|----------|------|
| macOS 14+ | SwiftUI MenuBarExtra（原生） | 原生支持，代码更简洁 |
| macOS 13 | NSStatusItem + NSPopover | 兼容运行，功能完全一致 |

### 2.3 技术栈

| 组件 | 技术选型 | 说明 |
|------|----------|------|
| 开发语言 | SwiftUI + AppKit 桥接 | 利用 SwiftUI 现代 UI 开发，必要时桥接 AppKit |
| 数据库 | Core Data | 支持超大文件夹（10万+图片），内置分批加载优化 |
| 最低系统 | macOS 13.0 | 兼容 Intel 和 Apple Silicon |
| 架构模式 | MVVM | 清晰的职责分离，便于维护和测试 |
| 文件监听 | FSEvents + 手动刷新 | 系统级事件推送，零磁盘轮询，低功耗 |
| 分发方式 | 直接分发 .dmg | V1.0 不上架 App Store，无沙盒限制 |

### 2.4 分发方式说明

V1.0 采用直接分发 .dmg，不上架 Mac App Store：
- 无沙盒限制，可直接访问用户文件夹
- FSEvents 完整可用
- 需要 Apple 公证（Notarization）保持用户信任

---

## 3. 数据模型设计

### 3.1 WallpaperImage — 壁纸图片实体

| 字段 | 类型 | 索引 | 说明 |
|------|------|:----:|------|
| id | UUID | ✓ | 图片唯一标识符（主键） |
| url | URL | ✓ | 图片文件完整路径，用于加载和去重 |
| fileName | String | | 文件名，用于 UI 显示 |
| fileSize | Int64 | | 文件大小（字节） |
| resolution | String? | | 图片分辨率（如 1920x1080） |
| rating | Int16 | ✓ | 用户评分：正数=Like（1-100），负数=Dislike（-1到-100），0=未评价 |
| isBlocked | Bool | ✓ | 是否被屏蔽，true 时完全排除出调度 |
| lastAccessDate | Date? | ✓ | 上次被设置为壁纸的时间 |
| accessCount | Int32 | | 被设置为壁纸的累计次数 |
| needsThumbnailGeneration | Bool | | 是否需要生成缩略图 |
| thumbnailPath | String? | | 缩略图文件路径，分离存储 |
| source | ImageSource | | 所属图片源（多对一关系） |
| collections | Set\<Collection\> | | 所属集合列表（多对多关系） |

#### rating 字段说明

| rating 值 | 含义 | 调度影响 |
|-----------|------|----------|
| 1 ~ 100 | Like，默认 +50 | 权重加成，出现概率提高 |
| 0 | 未评价（默认） | 基础权重 50，正常参与调度 |
| -1 ~ -100 | Dislike，默认 -50 | 权重降低，出现概率减少但不消失 |

**互斥规则**：Like 和 Dislike 互斥。点击 ❤️ 时若已有负数 rating 则自动清零再设正值，反之亦然。`isBlocked` 独立于 rating。

### 3.2 ImageSource — 图片源实体

> **注意**：`isActive` 字段已从数据模型中移除。图片源存在即参与数据库管理，是否参与调度由关联的 Collection 决定。

| 字段 | 类型 | 索引 | 说明 |
|------|------|:----:|------|
| id | UUID | ✓ | 图片源唯一标识符（主键） |
| type | String | | "local" 或 "cloud"（V1.1预留） |
| name | String | | 显示名称，冲突时自动追加数字后缀 |
| path | URL? | | 本地文件夹路径（仅 local 类型） |
| apiEndpoint | String? | | 云端 API 地址（V1.1预留） |
| useAsCollection | Bool | | 是否自动创建对应的 folder 集合 |
| images | Set\<WallpaperImage\> | | 该图片源包含的所有图片（一对多） |
| derivedCollections | Set\<Collection\> | | 由此图片源派生的文件夹集合（一对多） |

### 3.3 Collection — 集合实体

| 字段 | 类型 | 索引 | 说明 |
|------|------|:----:|------|
| id | UUID | ✓ | 集合唯一标识符（主键） |
| topic | String | | 集合名称，用户可自由编辑 |
| preferenceLevel | Int16 | | 集合偏好程度（1-100，默认50） |
| createdAt | Date | | 创建时间，用于排序（倒序，新的在前） |
| sourceType | Int16 | | 0=manual（手动），1=folder（图片源自动生成） |
| sourceImageSource | ImageSource? | | 关联图片源（仅 sourceType=1 时有效） |
| color | String | | 集合在图片管理器中的标识颜色（系统自动分配） |
| images | Set\<WallpaperImage\> | | 集合中的图片（多对多关系） |

### 3.4 DisplaySetting — 显示器设置实体

每个显示器独立保存调度设置。

| 字段 | 类型 | 说明 |
|------|------|------|
| id | UUID | 主键 |
| screenID | String | NSScreen 的唯一标识符 |
| changeInterval | TimeInterval | 壁纸切换间隔（秒），默认 3600 |

### 3.5 两种集合类型对比

| 维度 | 🌟 手动集合 | 📁 文件夹集合 |
|------|------------|--------------|
| 创建方式 | 用户点击"+ 创建" | 图片源勾选 As Collection 自动创建 |
| 图片来源 | 可从任意 ImageSource 挑选 | 固定来自绑定的单一 ImageSource |
| 图片管理 | 用户手动添加/删除 | 自动同步，不可手动修改 |
| 删除操作 | 彻底删除，弹确认框 | 取消绑定，图片源保留，同时将对应 ImageSource 的 useAsCollection 设为 false |

### 3.6 数据库优化策略

| 策略 | 说明 | 配置值 |
|------|------|--------|
| 分批加载 | 避免一次加载大量数据到内存 | fetchBatchSize = 50 |
| 索引优化 | 常用查询字段建立索引 | id, url, rating, isBlocked, lastAccessDate |
| 异步导入 | 后台队列分批处理文件夹导入 | 每批 100 张图片 |
| 缩略图分离 | 缩略图单独存储，避免数据库膨胀 | 存储在缓存目录 |

---

## 4. 核心功能模块

### 4.1 图片源管理

#### 支持的文件类型（硬编码，不在 UI 暴露）

默认支持：JPEG / PNG / HEIC / GIF / TIFF / BMP
默认不支持：WEBP / RAW / SVG

#### 本地文件夹管理

| 功能 | 说明 |
|------|------|
| 添加文件夹 | NSOpenPanel 选择文件夹，异步扫描，每批 100 张 |
| 删除文件夹 | 直接删除，无确认框。同时删除所有关联图片记录和 folder 集合 |
| 重命名 | 双击标题进入可编辑状态，回车确认，ESC 取消 |
| 实时监听 | FSEvents 监听变化，新增/删除图片自动同步 |
| 手动刷新 | 右键菜单触发，强制全量扫描 |

### 4.2 集合管理

#### As Collection 机制

- 每个 ImageSource 有一个 **As Collection toggle**
- 勾选 → 自动创建对应 📁 folder 集合，图片参与调度
- 取消勾选 → 对应 folder 集合删除，图片退出调度
- 顶部全选复选框：全选/半选/未选三种状态，双向联动

#### 集合操作

| 操作 | 🌟 手动集合 | 📁 文件夹集合 |
|------|------------|--------------|
| 创建 | 点击"+ 创建"，输入名称 | As Collection 勾选时自动创建 |
| 重命名 | 双击标题 | 双击标题 |
| 删除 | 悬停显示×，点击，弹确认框 | 悬停显示×，点击，弹确认框 |
| 调整偏好 | 拖动滑块（1-100） | 拖动滑块（1-100） |
| 管理图片 | ⚙️ 打开图片管理器 | 不支持，自动同步 |

#### 删除确认文案

| 集合类型 | 文案 |
|----------|------|
| 🌟 手动集合 | "确定要删除集合「{名称}」吗？此操作不可撤销，图片文件不会被删除。" |
| 📁 文件夹集合 | "确定要将「{名称}」从集合中移除吗？图片源数据将保留，As Collection 将自动取消勾选。" |

### 4.3 用户评价系统

| 操作 | 按钮 | 效果 | 撤销 |
|------|------|------|------|
| Like | ❤️ | rating = +50，权重提升 | 再次点击归零 |
| Dislike | 👎 | rating = -50，权重降低 | 再次点击归零 |
| 屏蔽 | 🚫 | isBlocked = true，永不出现 | 在 Blocked Images 页面恢复 |

**🚫 屏蔽交互流程**：点击🚫 → Popover 关闭 → 系统原生 Alert 弹出 → 用户确认/取消

### 4.4 双层权重调度策略

#### 第一层：集合选择（轮盘赌算法）

```
各集合 preferenceLevel 求和 → 按比例随机选中集合
若某集合所有图片均被屏蔽 → 跳过该集合
若所有集合均被跳过 → 壁纸不变，菜单栏图标显示异常角标
```

#### 第二层：图片选择

```
imageWeight = 基础权重(50)
            + rating 值（正数加分，负数减分）
            × 最近使用惩罚（24小时内出现过则 × 0.5）
            × 访问频率惩罚（累计超过10次则 × 0.67）
最终权重不得低于 1（保护逻辑）
isBlocked = true 的图片直接排除
```

#### 权重参数（用户可在 Advanced 页面调整）

| 参数 | 默认值 | 说明 |
|------|--------|------|
| 集合/图片权重比例 | 70% / 30% | 单滑块控制，两者之和永远为 100% |
| 最近使用衰减时间 | 24小时 | 可选：1/6/12/24/48/72 小时 |

### 4.5 多显示器支持

- 使用 `NSWorkspace.shared.setDesktopImageURL(_:for:options:)` 为每个 `NSScreen` 单独设置
- 每个显示器完全独立调度，互不影响
- 每个显示器有独立的 DisplaySetting 记录
- 热插拔：新接入显示器自动检测，默认间隔 Every Hour

### 4.6 调度策略（V1.0 仅实现时间间隔）

| 间隔选项 | 说明 |
|----------|------|
| Every 5 Seconds | 开发测试用，Release 版本保留 |
| Every Minute | |
| Every 5 Minutes | |
| Every 15 Minutes | |
| Every 30 Minutes | |
| Every Hour | 默认值 |
| Every Day | |

### 4.7 文件夹监听机制

- FSEvents 实时监听所有已添加文件夹
- 新增图片 → 自动导入，关联 folder 集合自动同步
- 删除图片 → 自动移除记录，缩略图缓存自动清理
- 手动刷新 → 右键菜单触发，强制全量扫描

---

## 5. UI 设计规范概览

详细规范见独立文档：
- `SpotView_Panel_UI_Spec.md`：菜单栏面板
- `SpotView_Settings_UI_Spec.md`：设置窗口
- `SpotView_ImageManager_UI_Spec.md`：图片管理器

### 5.1 菜单栏图标状态

| 状态 | 图标表现 |
|------|----------|
| 正常运行 | photo.on.rectangle（SF Symbol） |
| 壁纸切换中 | 图标短暂闪烁 |
| 异常（所有图片被屏蔽） | 红色角标 |

### 5.2 Settings 窗口规格

| 属性 | 值 |
|------|-----|
| 初始尺寸 | 700×500px |
| 最小尺寸 | 600×400px |
| 风格 | macOS System Settings 风格 |

### 5.3 Settings Sidebar 导航

| 导航项 | V1.0 状态 |
|--------|-----------|
| General | ✓ 实现 |
| Gallery | ✓ 实现 |
| Displays | ✓ 实现 |
| Advanced | ✓ 实现（仅权重设置） |
| About | ✓ 实现 |

---

## 6. 设置项详细设计

### 6.1 General

**分组：System**
| 设置项 | 控件 | 默认值 | 说明 |
|--------|------|--------|------|
| Launch at login | Toggle | 关 | 开机自动启动，进入后台常驻状态 |

**分组：Appearance**
| 设置项 | 控件 | 默认值 | 说明 |
|--------|------|--------|------|
| Language | 下拉 | 跟随系统 | English / 中文 / 跟随系统，切换实时生效 |
| Color Scheme | 单选组 | System | Light / Dark / System |

**分组：Cache**
| 设置项 | 控件 | 说明 |
|--------|------|------|
| 缓存位置 | 只读文本 | ~/Library/Caches/SpotView/ |
| 当前缓存大小 | 只读文本 | 动态计算显示 |
| 清除缓存 | 按钮 | 清空所有缩略图，下次需要时重新生成 |

### 6.2 Gallery

#### Tab1：图片源

**列表项结构：**
```
📁 工作壁纸                          [×]  ← 悬停时出现
/Users/name/Pictures/Work
156张图片（扫描中显示?）  As Collection ●
```

- 悬停出现 × → 直接删除，无确认框
- 双击标题 → 可编辑状态，回车确认，ESC 取消
- As Collection toggle → 勾选创建 folder 集合，取消则删除对应集合

**顶部全选复选框：**
- ☑ 全选：所有图片源均勾选 As Collection
- － 半选：部分勾选
- □ 未选：全部未勾选
- 双向联动：单个变化影响全选状态，全选变化影响所有单个

**右键菜单：**
```
重命名
在 Finder 中显示
手动刷新
─────────────
删除
```

**底部操作：**
```
[+ 添加本地文件夹]
```

#### Tab2：集合

**列表项结构（🌟 手动集合）：**
```
🌟 我的最爱                          [×]  ← 悬停时出现
42张图片 · 来自3个图片源          [⚙️]
偏好 [░░░░░░░░░░░░░░░░] 85
```

**列表项结构（📁 文件夹集合）：**
```
📁 工作壁纸                          [×]  ← 悬停时出现
156张图片
偏好 [░░░░░░░░░░░░░░░░] 75
```

- 排序：按创建时间倒序，新的在最上面
- 双击标题 → 可编辑状态改名
- 悬停出现 × → 点击弹确认框删除
- 拖动滑块 → 实时调整 preferenceLevel
- ⚙️ → 打开图片管理器（仅手动集合）
- "来自X个图片源"：动态计算，图片源删除后自动更新

**顶部操作：**
```
集合                              [+ 创建]
```

#### Others 区域

```
Others
┌─────────────────────────────────────┐
│ 🚫  Blocked Images              [>] │
└─────────────────────────────────────┘
```

点击进入子页面：
- 列表展示所有 isBlocked = true 的图片
- 每条：缩略图 + 文件名 + 所属图片源
- [恢复] 按钮 → isBlocked = false，重新参与调度
- 空状态：显示"没有被屏蔽的图片"

### 6.3 Displays

**顶部显示器 Avatar 栏：**
- 复用 Panel 的正方形容器组件，尺寸缩小（displaysAvatarSize = 80px）
- 按显示器物理位置从左到右排列
- Avatar 下方显示显示器名称
- 显示当前壁纸缩略图，实时镜像
- 点击 Avatar → 下方显示该显示器的设置

**设置内容（V1.0 仅时间间隔）：**
```
Change Interval    [Every Hour ▼]

Every 5 Seconds / Every Minute / Every 5 Minutes /
Every 15 Minutes / Every 30 Minutes / Every Hour / Every Day
```

- 每个显示器完全独立设置
- 热插拔新显示器默认 Every Hour

### 6.4 Advanced

**分组：Scheduling Weight**
```
集合偏好                    图片评分
70%  ←——————————|——————————→  30%
```
- 单滑块控制，两侧标签实时更新
- 两者之和永远为 100%，逻辑上不可能出错

```
最近使用衰减时间    [24小时 ▼]
1小时 / 6小时 / 12小时 / 24小时 / 48小时 / 72小时
```

**底部：**
```
[恢复默认设置]  → 集合70% / 图片30% / 衰减24小时
```

**Debug 模式（正式版隐藏）：**
- 权重预览可视化条形图

### 6.5 About

```
[SpotView 图标]

SpotView
Version 1.0.0  ← 从 Bundle 动态读取，不硬编码
```

---

## 7. 边界情况与异常处理

| 场景 | 处理方式 |
|------|----------|
| 某集合所有图片均被屏蔽 | 跳过该集合，从其他集合重新选择 |
| 所有图片均被屏蔽 | 壁纸不变，菜单栏图标显示红色角标 |
| 图片源文件夹被 Finder 删除 | 图片源标记为不可用，相关图片保留记录但不参与调度 |
| 集合数量达到上限 32 个 | 禁用创建集合和 As Collection 操作，提示用户 |
| 图片文件损坏或无法读取 | 跳过该图片，记录错误日志 |
| 首次启动无图片源 | 显示空状态，面板引导用户进入设置 |
| 显示器热插拔 | 新接入自动检测，默认 Every Hour；断开自动移除 |
| rating 计算后权重 ≤ 0 | 强制设为最小值 1 |
| 删除📁集合 | 同时将对应 ImageSource 的 useAsCollection 设为 false |
| 扫描进行中图片数未知 | 显示 ? 占位，扫描完成后更新为具体数字 |

---

## 8. 缓存管理

### 缓存文件结构

```
~/Library/Caches/SpotView/
└── Thumbnails/
    ├── {图片ID}_thumbnail.jpg    # 120×80px，设置页列表缩略图
    ├── {图片ID}_medium.jpg       # 与显示器边框内壁纸区域等大
    └── {图片ID}_preview.jpg      # 预览大图（可选）
```

### 缓存机制

- 首次生成后缓存，避免重复 CPU 计算
- 图片从图片源移除时，对应缓存自动清理
- 缓存文件可安全手动删除，下次需要时自动重新生成
- 自动清理：LRU 算法，超出用户设定上限时触发

---

## 9. 本地化支持

| 语言 | 代码 | 状态 |
|------|------|------|
| English | en | V1.0 支持 |
| 简体中文 | zh-Hans | V1.0 支持 |
| 跟随系统 | system | V1.0 支持 |

### 实现方案

使用 macOS 标准 .strings 文件方案，支持用户在 app 内为 SpotView 单独设置语言。

**文件结构：**
```
en.lproj/Localizable.strings        ← 英文
zh-Hans.lproj/Localizable.strings   ← 简体中文
```

**启动时强制语言：**
```swift
// Execute at the earliest point in AppDelegate or app entry
if let savedLanguage = UserDefaults.standard.string(forKey: "language"),
   savedLanguage != "system" {
    UserDefaults.standard.set([savedLanguage], forKey: "AppleLanguages")
}
// "system" → do not write AppleLanguages, let system decide
// Falls back to English if no matching language found
```

**切换流程：**
1. 用户在 General 页面选择语言
2. 保存到 UserDefaults("language")
3. 页面显示 inline 提示文字（非 Alert，非弹窗）
4. 用户手动重启 app 后语言生效

**注意：** 语言切换不实时生效，必须重启 app。无立即重启按钮。

---

## 10. 性能要求

| 指标 | 目标值 | 测试条件 |
|------|--------|----------|
| 启动时间 | < 2 秒 | 从点击到菜单栏图标可交互 |
| 内存占用 | < 100MB | 管理 10,000 张图片时 |
| 缩略图加载 | < 500ms | 从点击菜单栏到面板缩略图显示 |
| 壁纸切换 | < 1 秒 | 从调度触发到系统完成设置 |
| 文件夹首次导入 | ≥ 1,000 张/秒 | 本地 SSD 环境 |
| 后台 CPU 占用 | < 1% | 无壁纸切换时的常驻状态 |

---

## 11. 代码常量定义

```swift
struct Constants {
    // 应用
    static let appName = "SpotView"

    // Panel
    static let popoverWidth: CGFloat = 380
    static let buttonAreaWidth: CGFloat = 30
    static let buttonSpacing: CGFloat = 12

    // 缩略图容器（Panel）
    static let thumbnailContainerSize: CGFloat = 220    // 正方形容器边长
    static let thumbnailBorderThickness: CGFloat = 3    // 显示器边框粗细
    static let thumbnailAspectRatioMin: CGFloat = 0.5   // aspectFit 最小比例阈值
    static let thumbnailAspectRatioMax: CGFloat = 2.0   // aspectFit 最大比例阈值

    // 缩略图容器（Displays 页面）
    static let displaysAvatarSize: CGFloat = 80         // 小版本正方形容器边长

    // 字体
    static let displayNameFontSize: CGFloat = 11
    static let captionFontSize: CGFloat = 11
    static let bodyFontSize: CGFloat = 12

    // 集合
    static let maxCollections = 32
    static let defaultCollectionPreference: Int16 = 50

    // 评分
    static let defaultRating: Int16 = 0
    static let defaultLikeRating: Int16 = 50
    static let defaultDislikeRating: Int16 = -50

    // 调度参数
    static let recentAccessHours = 24
    static let recentAccessPenalty: Double = 0.5
    static let accessCountThreshold: Int32 = 10
    static let accessFrequencyPenalty: Double = 0.67
    static let minimumImageWeight: Double = 1.0

    // 默认权重比例
    static let defaultCollectionWeightRatio: Double = 0.7
    static let defaultImageWeightRatio: Double = 0.3

    // 分批处理
    static let importBatchSize = 100
    static let fetchBatchSize = 50

    // 默认调度间隔
    static let defaultSchedulingInterval: TimeInterval = 3600  // Every Hour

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
}
```

---

## 12. 版本规划

### V1.0 (MVP) — 当前范围

| 功能模块 | 包含内容 |
|----------|----------|
| 图片源 | 本地文件夹管理，FSEvents 监听，手动刷新 |
| 集合 | 手动集合、文件夹集合、As Collection 机制 |
| 调度 | 时间间隔策略、双层权重算法 |
| 评价 | Like / Dislike / 屏蔽，Blocked Images 恢复页面 |
| 显示器 | 多显示器独立调度，热插拔检测 |
| Panel | 显示器 Avatar、实时镜像、图片信息折叠 |
| Settings | General / Gallery / Displays / Advanced / About |
| 图片管理器 | 三列布局、三种视图、快捷键分拣 |

### V1.1 — 规划中

| 功能模块 | 包含内容 |
|----------|----------|
| Cloud API | Unsplash、Bing 等 |
| 图片 Story | 图片描述信息展示 |
| 历史记录 | 壁纸更换历史 |
| 数据管理 | 数据库管理、屏蔽列表高级管理、日志、开发者模式 |
| 配置 | 导入导出备份 |

---

## 13. 待确认 / 后续观察事项

| 编号 | 事项 | 当前决策 | 观察计划 |
|------|------|----------|----------|
| P1 | 屏蔽操作确认框体验 | 使用原生 Alert | V1.1 根据反馈评估是否改为 Toast |
| P2 | 分发方式 | 直接分发 .dmg | 根据市场反馈决定是否上架 App Store |
| P3 | Like/Dislike 默认 rating | +50 / -50 | 根据实际调度效果调整 |

---

## 14. 术语表

| 术语 | 说明 |
|------|------|
| ImageSource | 图片源，本地文件夹（V1.0）或 Cloud API（V1.1） |
| Collection | 集合，壁纸调度的基本单位 |
| Manual Collection | 手动集合，用户手动创建，可从任意图片源挑选图片 |
| Folder Collection | 文件夹集合，由 As Collection 自动生成，内容与图片源同步 |
| As Collection | 图片源的开关，勾选后该图片源参与调度 |
| rating | 图片评分（-100到100），正=Like，负=Dislike，0=未评价 |
| isBlocked | 屏蔽标记，true 时永久退出调度 |
| preferenceLevel | 集合偏好程度（1-100），影响被选中概率 |
| FSEvents | macOS 文件系统事件 API，监听文件夹变化 |
| LRU | Least Recently Used，缓存自动清理策略 |
| Agent 模式 | 不在 Dock 显示图标，仅菜单栏常驻 |
| DisplaySetting | 每个显示器独立的调度设置记录 |

---

*文档版本：v3.1 · 最后更新：2026-03-11 · 状态：UI讨论确认版*

---

## 待优化记录

### WallpaperImage.url 字段存储方式

**当前方案：** 存储完整路径/URL

**问题描述：**

当前 `WallpaperImage.url` 在不同 ImageSource 类型下的存储内容：

| ImageSource 类型 | 当前存储内容 | 示例 |
|-----------------|-------------|------|
| 本地文件夹 | 完整本地路径 | `/Users/john/Pictures/Work/sunset.jpg` |
| Cloud API（V1.1） | 完整远程 URL | `https://api.unsplash.com/photos/abc123` |

**潜在优化方向：**

`ImageSource` 本身已经记录了 base 地址（本地文件夹路径 或 Cloud API base URL），`WallpaperImage` 理论上只需要存储相对部分：

| ImageSource 类型 | ImageSource 存储 | WallpaperImage 只需存储 |
|-----------------|-----------------|------------------------|
| 本地文件夹 | `/Users/john/Pictures/Work/` | `nature/sunset.jpg`（相对路径，含子目录） |
| Cloud API | `https://api.unsplash.com/` | `photos/abc123`（相对路径） |

访问时通过拼接得到完整地址：
```swift
let fullURL = imageSource.baseURL.appendingPathComponent(image.relativeURL)
```

**说明：** 相对路径需要包含子目录部分（如 `nature/sunset.jpg`，而非纯文件名 `sunset.jpg`），否则同一 ImageSource 下不同子文件夹中的同名文件无法区分，导致去重出错。纯文件名方案不可行。

**优化收益：**
- 数据更简洁，减少冗余存储
- ImageSource 路径变更时，只需更新一处，所有关联图片自动生效

**当前未优化的原因：**

1. **WallpaperImage 与 ImageSource 是可选关联**
   数据模型中 `WallpaperImage.source → ImageSource` 的 Delete Rule 为 Nullify，即 ImageSource 被删除时 source 字段被置为 nil，而不是级联删除 WallpaperImage。若只存文件名，source 为 nil 时无法拼出完整路径，图片记录变成无法访问的死记录。
   虽然当前业务逻辑上 ImageSource 删除使用 Cascade 规则会一并删除图片，但数据模型层面的 Nullify 设计留有隐患，完整路径方案更安全。

2. **去重逻辑依赖完整路径**
   FSEvents 增量更新和全量扫描的去重逻辑均通过 `fetch(by: url)` 实现，url 作为唯一标识符。若改为文件名，同名文件在不同子文件夹下会产生冲突（同一 ImageSource 下的 `a/photo.jpg` 和 `b/photo.jpg` 文件名相同但是不同文件）。除非同时存储相对路径而非纯文件名，否则去重会出错。

3. **Cloud API 扩展的不确定性**
   不同云服务的资源标识方式差异较大，有些用路径拼接，有些用独立 ID，有些用签名 URL。在 V1.1 具体 API 确定之前，贸然统一为"base + 相对路径"的拼接模式，可能反而限制了扩展性。完整 URL 方案对任何格式的资源标识都兼容。

4. **数据模型迁移成本**
   从完整路径改为相对路径，需要对现有所有 WallpaperImage 记录做数据迁移，将完整路径拆分为 base 和相对部分，涉及 Core Data 迁移策略，风险和成本较高。

**建议：** 在 V1.1 引入 Cloud API 时，结合具体 API 设计一并评估此优化。
