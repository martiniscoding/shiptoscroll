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
if [ -d "$BUILD/ShipToScroll_ShipToScroll.bundle" ]; then
  cp -R "$BUILD/ShipToScroll_ShipToScroll.bundle" "$APP/Contents/MacOS/"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>ShipToScroll</string>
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
