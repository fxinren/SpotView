# SpotView 补丁任务 TP01

> 本文档为补丁任务，在 T01–T18 完成后、T19 执行前应用。
> 修复内容：图标更新 + 国际化支持。
> 版本：v1.0 · 更新：2026-03-11

---

## TP01 · 补丁：图标更新 + 国际化

```
You are an expert macOS developer. Your task is to apply TP01: Icon Updates and Internationalization Patch to the existing SpotView codebase.

This patch must be applied BEFORE executing T19 and T20.

## Context
Tasks T01–T18 were completed before two rounds of spec changes:
1. Icon updates (SF Symbol names changed)
2. Internationalization (i18n support added)

This patch fixes all affected files to match the updated specs.

---

## Part 1: Icon Updates

### 1.1 SpotViewApp.swift
Find and replace:
- `systemImage: "photo.on.rectangle"` → `systemImage: "photo.tv"`

### 1.2 SettingsView.swift / SidebarView.swift
Find and replace all occurrences:
- `"display"` (SF Symbol for Displays nav item) → `"display.2"`
- `"slider.horizontal.3"` → `"gearshape.2"`
- `"info.circle"` → `"person.crop.circle.badge.questionmark"`
- `"gearshape"` (Settings button in Panel bottom bar) → `"gearshape.fill"`

Note: Be careful not to replace `"gearshape"` used as the General sidebar nav item.
The General nav item stays as `"gearshape"`. Only the Panel bottom bar Settings button changes to `"gearshape.fill"`.

### 1.3 PanelView.swift / BottomBarView.swift
Find and replace:
- Settings button icon `"gearshape"` → `"gearshape.fill"`

### 1.4 GalleryView.swift / CollectionListView.swift
Find and replace:
- `"star.fill"` → `"photo.stack"` (manual collection icon)
- `"folder.fill"` → `"folder"` (folder collection icon)

### 1.5 Verification
After all icon replacements, do a global search for the old icon names to confirm no stragglers:
- `photo.on.rectangle` (should only appear in comments, not in code)
- `slider.horizontal.3`
- `star.fill` (collection context only — heart.fill and hand.thumbsdown.fill are unchanged)
- `folder.fill`

---

## Part 2: Internationalization

### 2.1 Create Localization Files

Create two new files:

**en.lproj/Localizable.strings**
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

**zh-Hans.lproj/Localizable.strings**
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

// Note: Localizable.strings files should already exist from T03.
// If not, refer to SpotView_README.md Step 4 for manual creation instructions.

### 2.2 Update AppDelegate.swift

Add language initialization method and call it at the earliest point:

```swift
// Add this static method to AppDelegate
static func applyLanguageSetting() {
    guard let savedLanguage = UserDefaults.standard.string(forKey: "language"),
          savedLanguage != "system" else {
        // "system": do not override, let OS decide
        return
    }
    UserDefaults.standard.set([savedLanguage], forKey: "AppleLanguages")
    UserDefaults.standard.synchronize()
}

// Call in applicationWillFinishLaunching — BEFORE any UI is initialized
func applicationWillFinishLaunching(_ notification: Notification) {
    AppDelegate.applyLanguageSetting()
}
```

IMPORTANT: This must execute before any window or view is created.
applicationWillFinishLaunching fires earlier than applicationDidFinishLaunching.

### 2.3 Replace All Hardcoded UI Strings

Search the entire codebase for hardcoded UI strings and replace with NSLocalizedString.

Key files to check:
- GeneralView.swift
- GalleryView.swift
- ImageSourceListView.swift
- CollectionListView.swift
- BlockedImagesView.swift
- DisplaysView.swift
- AdvancedView.swift
- AboutView.swift
- PanelView.swift
- DisplayCardView.swift
- ButtonColumnView.swift
- SettingsView.swift / SidebarView.swift

Replacement pattern:
```swift
// Before (hardcoded)
Text("Launch at login")

// After (localized)
Text(NSLocalizedString("general.launch_at_login.title", comment: ""))
// or using SwiftUI shorthand:
Text("general.launch_at_login.title")  // works if key exists in .strings file
```

### 2.4 Update GeneralView.swift — Language Setting Inline Hint

Find the Language Picker in GeneralView and add the inline hint text below it:

```swift
Picker(NSLocalizedString("general.language.title", comment: ""), selection: $viewModel.language) {
    Text(NSLocalizedString("general.language.english", comment: "")).tag("en")
    Text(NSLocalizedString("general.language.chinese", comment: "")).tag("zh")
    Text(NSLocalizedString("general.language.system", comment: "")).tag("system")
}
.pickerStyle(.menu)

// Inline hint — show only when a specific language is selected (not "system")
if viewModel.language != "system" {
    Text(NSLocalizedString("general.language.restart_hint", comment: ""))
        .font(.system(size: 11))
        .foregroundColor(.secondary)
}
```

---

## Verification Checklist

After applying all changes:

- [ ] App compiles without errors or warnings
- [ ] Menu bar icon shows photo.tv
- [ ] Settings sidebar shows correct icons for all 5 items
- [ ] Manual collection shows photo.stack icon
- [ ] Folder collection shows folder icon
- [ ] Switching to 简体中文 in General, restarting app → all UI text appears in Chinese
- [ ] Switching to Follow System → app follows system language
- [ ] Language hint text appears below picker when non-system language is selected
- [ ] No hardcoded UI strings remain in View files (use grep to verify)

## Acceptance Criteria
- All icon changes applied, no old icon names remain in code
- .strings files created with complete key sets for both languages
- AppDelegate.applyLanguageSetting() called before any UI initialization
- All UI strings localized, no hardcoded text in View files
- Language switching works correctly after app restart
```
