#!/bin/bash
# Builds build/curfew (CLI), build/curfew-tests and build/Curfew.app. Plain swiftc: SwiftPM is not needed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
SW="swiftc -swift-version 5 -O"
$SW Sources/Core/*.swift Tests/main.swift -o build/curfew-tests
./build/curfew-tests
$SW Sources/Core/*.swift Sources/CLI/main.swift -o build/curfew
APP=build/Curfew.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fonts"
$SW Sources/Core/*.swift Sources/App/main.swift -o "$APP/Contents/MacOS/Curfew"
cp Resources/Fonts/* "$APP/Contents/Resources/Fonts/"
VERSION=$(cat VERSION)
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.curfew.app</string>
<key>CFBundleName</key><string>curfew</string>
<key>CFBundleExecutable</key><string>Curfew</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>ATSApplicationFontsPath</key><string>Fonts</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "built $APP ($VERSION)"
