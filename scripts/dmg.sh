#!/bin/bash
# Builds build/MenuVault.dmg: the app next to a shortcut to the Applications folder.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
volume=/Volumes/MenuVault
[ ! -e "$volume" ] || { echo "Eject $volume first." >&2; exit 1; }
work=$(mktemp -d)
trap 'hdiutil detach "$volume" -quiet 2>/dev/null || true; rm -rf "$work"' EXIT
mkdir "$work/files"
cp -R build/MenuVault.app "$work/files/"
ln -s /Applications "$work/files/Applications"
hdiutil create -quiet -volname MenuVault -srcfolder "$work/files" -fs HFS+ -format UDRW "$work/draft.dmg"
hdiutil attach -quiet -noautoopen "$work/draft.dmg"
# Finder stores the window layout in the disk image.
osascript <<'APPLESCRIPT'
with timeout of 60 seconds
    tell application "Finder"
        tell disk "MenuVault"
            open
            set current view of container window to icon view
            set toolbar visible of container window to false
            set bounds of container window to {300, 200, 840, 520}
            set position of item "MenuVault.app" of container window to {145, 119}
            set position of item "Applications" of container window to {395, 119}
            update without registering applications
            delay 1
            close container window
            open
            delay 1
            close container window
        end tell
    end tell
end timeout
APPLESCRIPT
# Finder writes the layout a little later; ejecting too early would lose it.
for key in Iloc icvp bwsp; do
    for _ in $(seq 60); do grep -qa "$key" "$volume/.DS_Store" 2>/dev/null && break; sleep 0.5; done
    grep -qa "$key" "$volume/.DS_Store" || { echo "Finder did not save the window layout ($key)." >&2; exit 1; }
done
sync
hdiutil detach -quiet "$volume"
# Finder saves its own default sort order and icon size, whatever the script above asks for.
# Mounted out of Finder's sight, so that it does not write the file again.
hdiutil attach -quiet -nobrowse -noautoopen "$work/draft.dmg"
python3 - "$volume/.DS_Store" <<'PYTHON'
import plistlib, struct, sys
path = sys.argv[1]
data = open(path, "rb").read()
start = data.index(b"bplist00", data.index(b"icvpblob"))
size = int.from_bytes(data[start - 4:start], "big")
blob = data[start:start + size]
old = plistlib.loads(blob)
number = lambda value: b"\x23" + struct.pack(">d", value)
text = lambda value: bytes([0x50 + len(value)]) + value.encode()
# The file has a fixed layout, so each value is replaced in place by one of the same length.
for before, after in [(text(old["arrangeBy"]), text("none")), (number(old["iconSize"]), number(112)), (number(old["textSize"]), number(13))]:
    assert len(before) == len(after) and blob.count(before) == 1, "unexpected layout data"
    blob = blob.replace(before, after)
new = plistlib.loads(blob)
assert new == {**old, "arrangeBy": "none", "iconSize": 112.0, "textSize": 13.0}
open(path, "wb").write(data[:start] + blob + data[start + size:])
PYTHON
# The mounted disk shows the same icon as the app.
cp Resources/AppIcon.icns "$volume/.VolumeIcon.icns"
xcrun SetFile -a C "$volume"
rm -rf "$volume/.fseventsd" "$volume/.Trashes"
hdiutil detach -quiet "$volume"
rm -f build/MenuVault.dmg
hdiutil convert -quiet "$work/draft.dmg" -format UDZO -imagekey zlib-level=9 -o build/MenuVault.dmg
echo "Done: build/MenuVault.dmg"
