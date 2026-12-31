#!/bin/bash
# Builds build/momban (CLI), build/momban-tests and build/Momban.app. Plain swiftc: SwiftPM is not needed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
SW="swiftc -swift-version 5 -O"
$SW Sources/Core/*.swift Tests/*.swift -o build/momban-tests
./build/momban-tests
$SW Sources/Core/*.swift Sources/CLI/main.swift -o build/momban
./build/momban-tests --command build/momban
# CLI smoke test on a throwaway data folder: every read-only command must run cleanly.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for c in status "status --json" config help "log 1"; do MOMBAN_DIR="$T" ./build/momban $c >/dev/null || { echo "CLI smoke test failed: momban $c"; exit 1; }; done
MOMBAN_DIR="$T" ./build/momban set youtube 30 >/dev/null && MOMBAN_DIR="$T" ./build/momban set linkedin-beitraege 10 >/dev/null && MOMBAN_DIR="$T" ./build/momban set youtube 60 >/dev/null && MOMBAN_DIR="$T" ./build/momban status >/dev/null || { echo "CLI smoke test failed: set/status"; exit 1; }
rc=0; MOMBAN_DIR="$T" ./build/momban unlock >/dev/null || rc=$?
[ "$rc" -eq 3 ] || { echo "CLI smoke test failed: unlock must refuse (exit $rc)"; exit 1; }
APP=build/Momban.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fonts"
$SW Sources/Core/*.swift Sources/App/*.swift -o "$APP/Contents/MacOS/Momban"
cp Resources/Fonts/* "$APP/Contents/Resources/Fonts/"
cp Resources/AppIcon.icns Resources/MenuBar.svg "$APP/Contents/Resources/"  # drawn by design/icon/draw.py
VERSION=$(cat VERSION)
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.momban.app</string>
<key>CFBundleName</key><string>Momban</string>
<key>CFBundleExecutable</key><string>Momban</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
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
