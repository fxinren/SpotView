<p align="center">
  <img src="SpotView/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="128" height="128" alt="SpotView Icon" />
</p>

<h1 align="center">SpotView</h1>

<p align="center">
  A lightweight, native macOS menu bar wallpaper manager built with SwiftUI.
</p>

---

## Key Features

- **Menu Bar Agent App** — Lives cleanly in the macOS menu bar with no Dock icon. Quick preview of current wallpapers for every connected display, with smooth horizontal slide switching via trackpad swipe or mouse wheel.
- **Multi-Display Scheduling** — Independent per-display configuration supporting **Auto Rotate**, configurable change intervals, and **Random** (weighted) vs. **Sequential** rotation modes.
- **Smart Weighted Selection** — Dual-layer scheduling powered by collection preference levels (1–100), individual image ratings (Like / Dislike), block list filtering, and recent-use decay.
- **Image Sources & Collections** — Manage multiple local folders with automatic FSEvents monitoring, folder-derived collections, and cross-source manual collections (reference-based, zero file duplication).
- **Image Manager** — Three-column workspace with **List**, **Grid**, and **Gallery** (filmstrip) views, drag-and-drop sorting, `1–9` keyboard shortcuts, and multi-select (`Cmd` / `Shift` click).
- **Metadata & Details** — Expandable panel showing file path (click to copy), resolution, file size, live scheduling countdown, and optional EXIF capture date / GPS coordinates.
- **Native Experience** — Supports Light / Dark / System appearance, custom thumbnail cache location, Launch at Login, and instant **English / 简体中文** switching without restarting.

## Requirements

- macOS 13.0 or later (Intel & Apple Silicon)
- Xcode 15+ (or macOS Command Line Tools for `build.sh`)

## Build & Run

Using the build script:

```bash
./build.sh
open SpotView.app
```

Or open `SpotView.xcodeproj` in Xcode and run (`⌘R`).
