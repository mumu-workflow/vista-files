#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="${VISTA_OUTPUT:-build/Vista.app}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -swift-version 5 -parse-as-library *.swift -o "$app/Contents/MacOS/Vista"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Vista</string>
<key>CFBundleDisplayName</key><string>Vista</string>
<key>CFBundleName</key><string>Vista</string>
<key>CFBundleIdentifier</key><string>local.vista.files</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3.2</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleIconFile</key><string>Vista</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
mkdir -p build/Vista.iconset
swift Assets/Icon.swift
iconutil -c icns build/Vista.iconset -o "$app/Contents/Resources/Vista.icns"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
