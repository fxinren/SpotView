# SpotView 开发操作指南

> 本文档指导你从零开始完成 SpotView V1.0 的开发流程。
> 按照步骤顺序执行，不要跳过任何手动操作。
> 版本：v1.0 · 更新：2026-03-11

---

## 文档清单

| 文档 | 用途 |
|------|------|
| SpotView_PRD_v3.1.md | 产品需求，数据模型，功能定义 |
| SpotView_Panel_UI_Spec.md | 菜单栏面板 UI 规范 |
| SpotView_Settings_UI_Spec.md | 设置窗口 UI 规范 |
| SpotView_ImageManager_UI_Spec.md | 图片管理器 UI 规范 |
| SpotView_Tech_Spec.md | 技术方案，代码模板，架构决策 |
| SpotView_Tasks.md | 任务拆分，20个任务详细说明 |
| SpotView_Prompts.md | T01–T20 完整 AI 提示词 |
| SpotView_Patch_TP01.md | 补丁任务 TP01 提示词（T18 完成后执行） |

---

## 第一步：手动创建 Xcode 工程

在执行任何 AI 任务之前，先手动在 Xcode 中创建项目。

### 1.1 创建项目

1. 打开 Xcode
2. File → New → Project
3. 选择 macOS → App
4. 填写项目信息：
   - Product Name: `SpotView`
   - Team: 选择你的开发者账号
   - Organization Identifier: 你的 Bundle ID 前缀，如 `com.yourname`
   - Interface: `SwiftUI`
   - Language: `Swift`
   - **Include Core Data: 勾选 YES**
5. 选择保存目录，点击 Create

### 1.2 基础配置

项目创建后，在 Xcode 中完成以下配置：

**Deployment Target：**
- 选择项目文件 → Targets → SpotView → General
- Minimum Deployments → macOS: `13.0`

**去掉 Sandbox（必须）：**
- Targets → SpotView → Signing & Capabilities
- 找到 App Sandbox，点击左侧 `–` 按钮删除
- SpotView 需要访问任意文件夹，Sandbox 会阻止文件夹访问

**去掉 Document 相关 Entitlements（如有）：**
- 检查 `SpotView.entitlements` 文件
- 删除所有 `com.apple.security.*` 相关条目
- 只保留空的 entitlements 文件即可

**设置 Agent 模式（无 Dock 图标）：**
- 选择 `Info.plist`
- 添加一行：
  - Key: `Application is agent (UIElement)`
  - Type: `Boolean`
  - Value: `YES`
- 或直接编辑 Info.plist 源码添加：
  ```xml
  <key>LSUIElement</key>
  <true/>
  ```

**添加 Localizations：**
- 选择项目文件 → Project → Info → Localizations
- 点击 `+`，添加 `Chinese Simplified`
- English 默认已存在

**设置 Bundle Identifier：**
- Targets → SpotView → General → Bundle Identifier
- 设置为你的 Bundle ID，如 `com.yourname.SpotView`

**Code Signing：**
- Targets → SpotView → Signing & Capabilities
- Team: 选择你的 Apple 开发者账号
- Signing Certificate: 选择 `Sign to Run Locally`（开发阶段）

### 1.3 验证工程

配置完成后，Command+R 运行，确认：
- 应用启动后 Dock 中没有图标
- 菜单栏出现默认应用图标
- 控制台无报错

---

## 第二步：执行 T01（项目初始化）

打开 `SpotView_Prompts.md`，复制 **T01** 提示词，交给 AI 执行。

**AI 会创建以下文件：**
- `App/SpotViewApp.swift`
- `App/AppDelegate.swift`
- `App/AppContainer.swift`
- `Persistence/PersistenceController.swift`

**完成后验证：**
- Command+R 运行，菜单栏出现 `photo.tv` 图标
- 点击图标显示占位文字

---

## 第三步：执行 T02（Core Data 模型）

复制 **T02** 提示词，交给 AI 执行。

**AI 会修改：**
- `SpotView.xcdatamodeld`：定义所有实体和关系

**完成后验证：**
- 编译通过，无警告

---

## 第四步：执行 T03（常量、通知、本地化文件）

复制 **T03** 提示词，交给 AI 执行。

### ⚠️ T03 需要手动操作（必须先执行）

**在将提示词交给 AI 之前，先手动创建本地化文件（以下为 Xcode 15.2 操作步骤）：**

**第一部分：创建 Localizable.strings 文件**

1. File → New → File from Template（或 Command+N）
2. 搜索框输入 `strings`
3. 选择 **Strings File**（不是 StringsDict File）
4. 点击 Next
5. 文件名填写 `Localizable`（大小写敏感，必须完全一致）
6. 确认 Target 勾选了 SpotView
7. 点击 Create

**第二部分：启用双语本地化**

1. 在左侧导航栏选中刚创建的 `Localizable.strings`
2. 打开右侧 File Inspector（Command+Option+1）
3. 找到 **Localization** 区域
4. 点击 **Localize...** 按钮
5. 弹窗选择 English，点击 Localize
6. 回到 File Inspector，在语言列表中勾选 **Chinese Simplified**
7. Xcode 自动在项目根目录生成：
   ```
   en.lproj/Localizable.strings
   zh-Hans.lproj/Localizable.strings
   ```

**完成手动操作后，再将 T03 提示词交给 AI**，让 AI 填充两个 .strings 文件的内容以及创建 Constants.swift 和 Notifications.swift。

---

## 第五步：执行 T04（Repository 层）

复制 **T04** 提示词，交给 AI 执行。无需手动操作。

---

## 第六步：执行 T05–T10（Service 层）

依次复制以下提示词，逐个交给 AI 执行：

| 提示词 | 任务 |
|--------|------|
| T05 | ThumbnailService |
| T06 | ImageSourceService |
| T07 | FileMonitorService |
| T08 | SyncService |
| T09 | WallpaperScheduler |
| T10 | LaunchAtLoginService |

每个任务完成后确认编译通过，再执行下一个。

---

## 第七步：执行 T11–T18（UI 层）

依次复制以下提示词，逐个交给 AI 执行：

| 提示词 | 任务 | 备注 |
|--------|------|------|
| T11 | Settings 窗口骨架 | 先执行 |
| T12 | Panel UI | |
| T13 | General 页面 | |
| T14 | Gallery 页面 | |
| T15 | Displays 页面 | |
| T16 | Advanced 页面 | |
| T17 | About 页面 | |
| T18 | 图片管理器 | 最复杂，耐心等待 |

每个任务完成后确认编译通过，再执行下一个。

---

## 第八步：执行 TP01（补丁任务）

T01–T18 全部完成后，**在执行 T19 之前**，必须先执行补丁任务。

打开 `SpotView_Patch_TP01.md`，复制提示词，交给 AI 执行。

**TP01 修复内容：**
- 更新所有 SF Symbol 图标名称
- 替换所有硬编码 UI 字符串为 NSLocalizedString
- 补充 AppDelegate 语言初始化逻辑
- 补充 GeneralView Language 设置项的 inline 提示文字

**完成后按 TP01 末尾的验收清单逐项验证。**

---

## 第九步：执行 T19（AppContainer 组装）

复制 **T19** 提示词，交给 AI 执行。

**完成后验证：**
- 应用完整启动，所有功能模块正常工作
- Panel 显示真实壁纸缩略图
- Settings 所有页面可以正常打开

---

## 第十步：执行 T20（端到端测试）

复制 **T20** 提示词，交给 AI 执行。

按照 T20 中的测试清单逐项验证，修复所有发现的问题。

---

## 完整执行顺序

```
手动创建 Xcode 工程（第一步）
    ↓
T01 项目初始化
    ↓
T02 Core Data 模型
    ↓
手动创建 Localizable.strings（第四步手动操作）
    ↓
T03 常量、通知、本地化
    ↓
T04 Repository 层
    ↓
T05 → T06 → T07 → T08 → T09 → T10（Service 层）
    ↓
T11 → T12 → T13 → T14 → T15 → T16 → T17 → T18（UI 层）
    ↓
TP01 补丁任务（图标 + 国际化修复）
    ↓
T19 AppContainer 组装
    ↓
T20 端到端测试
```

---

## 注意事项

- 每个 Task 完成后必须确认编译通过，再执行下一个
- 如果 AI 生成的代码有编译错误，在同一对话中让 AI 修复，不要跳过
- T18 图片管理器是最复杂的任务，如果 AI 一次生成不完整，可以拆分多次执行
- TP01 必须在 T19 之前执行，否则 T19 组装后语言切换功能不工作
