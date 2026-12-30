#!/bin/zsh
# Builds "Songsong Cursor.app", zips it for download, and installs it in ~/Applications (skip with --no-install).
set -euo pipefail
cd "$(dirname "$0")"
APP="build/Songsong Cursor.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/Songsong.iconset
# One app for Apple Silicon and Intel, macOS 14 and later.
echo "Compiling Swift for arm64 and x86_64"
pids=()
for arch in arm64 x86_64; do
  swiftc -O -wmo -target $arch-apple-macos14.0 -o build/SongsongCursor-$arch Sources/*.swift & pids+=($!)
done
for p in $pids; do wait $p; done
lipo -create build/SongsongCursor-arm64 build/SongsongCursor-x86_64 -output "$APP/Contents/MacOS/SongsongCursor"

echo "Swift build took ${SECONDS}s. Rendering the icon set"
icon_start=$SECONDS
"$APP/Contents/MacOS/SongsongCursor" --iconset build/Songsong.iconset
iconutil -c icns -o "$APP/Contents/Resources/Songsong.icns" build/Songsong.iconset
echo "Icons took $((SECONDS - icon_start))s. Assembling and signing the app"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Songsong Cursor</string>
    <key>CFBundleDisplayName</key><string>Songsong Cursor</string>
    <key>CFBundleIdentifier</key><string>local.songsongcursor</string>
    <key>CFBundleExecutable</key><string>SongsongCursor</string>
    <key>CFBundleIconFile</key><string>Songsong</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>2.0.4</string>
    <key>CFBundleVersion</key><string>11</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array>$(for f in Languages/*.json; do echo -n "<string>$(basename $f .json)</string>"; done)</array>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
cp -R Sounds Languages "$APP/Contents/Resources/"; rm -f "$APP"/Contents/Resources/Languages/*.{py,md}(N)
codesign --force --deep --sign - -r='designated => identifier "local.songsongcursor"' "$APP"
ditto -c -k --keepParent "$APP" build/Songsong-Cursor.zip
[[ "${1:-}" == "--no-install" ]] && { echo "Built: build/Songsong-Cursor.zip"; exit 0; }
mkdir -p ~/Applications
pkill -x SongsongCursor 2>/dev/null || true
rm -rf ~/Applications/"Songsong Cursor.app"
cp -R "$APP" ~/Applications/
echo "Installed: ~/Applications/Songsong Cursor.app"
