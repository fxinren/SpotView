#!/bin/bash
set -euo pipefail

# Configuration
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$DIR"

APP_NAME="SpotView.app"
APP_DIR="$DIR/$APP_NAME"
ARCH="$(uname -m)"
MODULE_CACHE="${SWIFT_MODULE_CACHE_PATH:-/tmp/spotview-module-cache}"

echo "Building $APP_NAME for $ARCH (macOS 13.0+)..."

# 1. Prepare App Bundle Structure
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

# 2. Collect active Swift source files (exclude unused draft ScreenModel.swift)
SOURCES=()
while IFS= read -r file; do
    SOURCES+=("$file")
done < <(find SpotView/App SpotView/Persistence SpotView/Utilities SpotView/Services SpotView/ViewModels SpotView/Views/Panel SpotView/Views/Settings SpotView/Views/ImageManager -name '*.swift' ! -name 'ScreenModel.swift' | sort)

# 3. Compile Swift Source Code
swiftc \
    -module-cache-path "$MODULE_CACHE" \
    -o "$APP_DIR/Contents/MacOS/SpotView" \
    "${SOURCES[@]}" \
    -framework SwiftUI \
    -framework AppKit \
    -framework CoreData \
    -framework ImageIO \
    -target "${ARCH}-apple-macosx13.0"

# 4. Compile Core Data Model
xcrun momc SpotView/SpotView.xcdatamodeld "$APP_DIR/Contents/Resources/SpotView.momd"

# 5. Copy and complete Info.plist (Xcode normally injects these bundle keys)
cp SpotView/Info.plist "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string SpotView" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleExecutable SpotView" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string com.spotview.SpotView" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.spotview.SpotView" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleName string SpotView" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleName SpotView" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundlePackageType string APPL" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundlePackageType APPL" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string 1.0.0" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString 1.0.0" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleVersion string 1" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 1" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :LSMinimumSystemVersion string 13.0" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :LSMinimumSystemVersion 13.0" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon.icns" "$APP_DIR/Contents/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile AppIcon.icns" "$APP_DIR/Contents/Info.plist"

# 6. Copy Localizations and App Icon
cp -R SpotView/en.lproj "$APP_DIR/Contents/Resources/"
cp -R SpotView/zh-Hans.lproj "$APP_DIR/Contents/Resources/"
if [ -f "SpotView/Resources/AppIcon.icns" ]; then
    cp "SpotView/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi

# 7. Ad-hoc sign and refresh Finder metadata
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true
touch "$APP_DIR"

echo "Build succeeded!"
echo "To run the app and test the menu bar icon (LSUIElement mode):"
echo "open $APP_NAME"
