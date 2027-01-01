#!/bin/bash
# Builds build/MenuVault.app.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --product MenuVault
app=build/MenuVault.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cp "$(swift build -c release --show-bin-path)/MenuVault" "$app/Contents/MacOS/"
# Debug symbols contain the local folder paths of the person who builds the app.
strip -S -x "$app/Contents/MacOS/MenuVault"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.mgokberkarslan.menuvault</string>
<key>CFBundleName</key><string>MenuVault</string>
<key>CFBundleDisplayName</key><string>MenuVault</string>
<key>CFBundleExecutable</key><string>MenuVault</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>tr</string><string>de</string><string>fr</string><string>es</string></array>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>LSMultipleInstancesProhibited</key><true/>
</dict></plist>
PLIST
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
echo "Done: $app"
