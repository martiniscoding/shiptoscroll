#!/bin/bash
# Wraps the SwiftPM binary in a real ShipToScroll.app.
#
# A loose executable cannot own a menu bar item, show in the Dock properly or
# read its own resources, so even for testing we need a bundle. Once Xcode is
# installed this script goes away and the Xcode project builds the bundle.
set -euo pipefail

CONFIG="${1:-debug}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/.build/$CONFIG"
APP="$ROOT/.build/ShipToScroll.app"

swift build -c "$CONFIG" --package-path "$ROOT"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BUILD/ShipToScroll" "$APP/Contents/MacOS/ShipToScroll"

# SwiftPM puts resources in a .bundle next to the binary; it has to travel
# with it, because Bundle.module looks for it beside the executable.
for resource_bundle in "$BUILD"/*.bundle; do
  [ -d "$resource_bundle" ] && cp -R "$resource_bundle" "$APP/Contents/MacOS/"
done

# Build the Dock / Finder icon from the lamb. iconutil wants a folder of
# PNGs at the sizes macOS asks for, which sips resizes for us.
ICON_SRC="$ROOT/Sources/ShipToScrollKit/Resources/app-icon.png"
if [ -f "$ICON_SRC" ]; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for size in 16 32 64 128 256 512 1024; do
    sips -z $size $size "$ICON_SRC" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1
  done
  # The @2x names are the same images one size up.
  for size in 16 32 128 256 512; do
    cp "$ICONSET/icon_$((size * 2))x$((size * 2)).png" "$ICONSET/icon_${size}x${size}@2x.png" 2>/dev/null || true
  done
  rm -f "$ICONSET/icon_64x64.png" "$ICONSET/icon_1024x1024.png"
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" >/dev/null 2>&1 || true
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>ShipToScroll</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>com.shiptoscroll.app</string>
  <key>CFBundleName</key><string>ShipToScroll</string>
  <key>CFBundleDisplayName</key><string>ShipToScroll</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <!-- Shown in the macOS Automation prompt when we first talk to a browser. -->
  <key>NSAppleEventsUsageDescription</key>
  <string>ShipToScroll checks which site your browser is showing so it can lock it when your vault is empty.</string>
</dict>
</plist>
PLIST

# Ad-hoc signature. Real signing and notarisation come with the release work.
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

echo "Built $APP"
