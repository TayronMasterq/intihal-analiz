#!/bin/bash
set -euo pipefail

PACKAGE="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$(dirname "$PACKAGE")/dist"
APP="$DIST/IntihalAnaliz.app"
SWIFT=(swift build -c release --package-path "$PACKAGE")
"${SWIFT[@]}"
BIN_DIR="$("${SWIFT[@]}" --show-bin-path)"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
install -m 755 "$BIN_DIR/IntihalAnaliz" "$APP/Contents/MacOS/IntihalAnaliz"
if [[ -f "$PACKAGE/Resources/AppIcon.icns" ]]; then
    install -m 644 "$PACKAGE/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi
/usr/bin/printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
'<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
'<plist version="1.0"><dict>' \
'<key>CFBundleName</key><string>İntihal Analiz</string>' \
'<key>CFBundleDisplayName</key><string>İntihal Analiz</string>' \
'<key>CFBundleIdentifier</key><string>com.tayron.intihalanaliz</string>' \
'<key>CFBundleExecutable</key><string>IntihalAnaliz</string>' \
'<key>CFBundlePackageType</key><string>APPL</string>' \
'<key>CFBundleDevelopmentRegion</key><string>tr</string>' \
'<key>CFBundleIconFile</key><string>AppIcon</string>' \
'<key>CFBundleVersion</key><string>1</string>' \
'<key>CFBundleShortVersionString</key><string>1.1</string>' \
'<key>LSMinimumSystemVersion</key><string>13.0</string>' \
'<key>NSHighResolutionCapable</key><true/>' \
'<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>' \
'</dict></plist>' > "$APP/Contents/Info.plist"
/usr/bin/plutil -lint "$APP/Contents/Info.plist"
/usr/bin/codesign --force --deep --sign - "$APP"
/usr/bin/codesign --verify --deep --strict "$APP"
printf 'Uygulama: %s\n' "$APP"
