#!/bin/sh
# How the window of Condu.dmg looks: the picture behind the signs, and where
# Finder puts them. Writes scripts/dmg/ground.tiff and scripts/dmg/DS_Store,
# which scripts/package.sh copies into every .dmg. Only needed when that window
# changes; macOS asks once whether your terminal may control Finder.
#
# Only Finder writes such a .DS_Store, so it sets a made-up disk up here, one
# time. It is made under /private/tmp: Finder notes where the disk's file lies,
# and the path of a home folder would go out with every Condu.
set -eu
cd "$(dirname "$0")/.."
TMP="$(mktemp -d /private/tmp/condu-dmg.XXXXXX)"
# (Not in /Volumes, where a downloaded Condu.dmg may be open already.)
DISK="$TMP/mounted"
done_() { hdiutil detach -quiet "$DISK" 2>/dev/null || true; rm -rf "$TMP"; }
trap done_ EXIT

swift scripts/dmg/ground.swift "$TMP"
tiffutil -cathidpicheck "$TMP/ground.png" "$TMP/ground@2x.png" -out scripts/dmg/ground.tiff 2>/dev/null

mkdir -p "$TMP/disk/.background" "$TMP/disk/Condu.app"
cp scripts/dmg/ground.tiff "$TMP/disk/.background/"
ln -s /Applications "$TMP/disk/Applications"
hdiutil create -quiet -volname Condu -srcfolder "$TMP/disk" -fs HFS+ -format UDRW "$TMP/window.dmg"
mkdir "$DISK"
hdiutil attach -quiet -noautoopen -mountpoint "$DISK" "$TMP/window.dmg"
osascript - "$DISK" <<'SCRIPT'
-- By the window and by paths: a disk's name leads Finder to another Condu that is open.
on run {place}
	with timeout of 90 seconds
		tell application "Finder"
			open ((POSIX file place) as alias)
			delay 1
			set w to Finder window 1
			if POSIX path of (target of w as alias) does not contain "condu-dmg" then error "the window in front is another one"
			set current view of w to icon view
			set toolbar visible of w to false
			set statusbar visible of w to false
			set bounds of w to {300, 200, 960, 628}
			set looks to icon view options of w
			set arrangement of looks to not arranged
			set icon size of looks to 128
			set text size of looks to 13
			set label position of looks to bottom
			set shows item info of looks to false
			set background picture of looks to ((POSIX file (place & "/.background/ground.tiff")) as alias)
			set position of item "Condu.app" of w to {170, 180}
			set position of item "Applications" of w to {490, 180}
			-- (Without it Finder keeps all of this to itself.)
			update ((POSIX file place) as alias)
			delay 1
			close w
		end tell
	end timeout
end run
SCRIPT
sync
# Finder writes it when it has time to.
for _ in $(seq 40); do grep -q icvp "$DISK/.DS_Store" 2>/dev/null && grep -q Iloc "$DISK/.DS_Store" && break; sleep 1; done
cp "$DISK/.DS_Store" scripts/dmg/DS_Store
# Nobody's name goes out with it. (Finder writes some words with two bytes a letter.)
python3 - "$(id -un)" "$(id -F)" "$(scutil --get ComputerName)" <<'LOOK' || { rm scripts/dmg/DS_Store; exit 1; }
import struct, sys
data = open("scripts/dmg/DS_Store", "rb").read()
for word in ["/Users/"] + [w for w in sys.argv[1:] if w]:
    if any(word.encode(e) in data for e in ("utf-8", "utf-16-be", "utf-16-le")):
        sys.exit("FAIL: Finder wrote a home folder or a name into it: " + word)
for needed in (b"icvp", b"bwsp", b"ground.tiff"):
    if needed not in data:
        sys.exit("FAIL: Finder left out " + needed.decode())
for name, x in (("Condu.app", 170), ("Applications", 490)):
    if name.encode("utf-16-be") + b"Ilocblob" + struct.pack(">III", 16, x, 180) not in data:
        sys.exit("FAIL: Finder put " + name + " somewhere else")
LOOK
echo "scripts/dmg: $(stat -f '%N %z bytes' scripts/dmg/ground.tiff scripts/dmg/DS_Store | tr '\n' ' ')"
