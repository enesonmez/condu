#!/bin/sh
# Makes what is handed out: dist/Condu-<version>.zip, which is also what an
# update fetches, dist/Condu-<version>.dmg, to drag into Applications, and,
# with the key of `make update-key`, the feed that announces them.
#
#   make package CONDU_PACKAGE_URL=https://…/Condu-<version>.zip
#
# The address is where the .zip will lie; only you know it. Without it, or
# without the key, there is no feed. Nothing is uploaded.
#
# The app is built anew, without the tests' way in (-DSHIP), into a folder of
# its own: build/Condu.app, which the tests drive, stays as it is. The gates
# look at this very app. CONDU_KEYCHAIN=<file> takes the key from that
# keychain instead of yours, for trying this script.
set -eu
cd "$(dirname "$0")/.."
WORK=build/package
APP="$WORK/Condu.app"
URL="${CONDU_PACKAGE_URL:-}"

rm -rf "$WORK"
mkdir -p "$WORK" dist
# (Its build files apart too: the next `make app` then has nothing to build again.)
sh scripts/build-app.sh "$APP" -Xswiftc -DSHIP --scratch-path .build/ship
VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")"
ZIP="dist/Condu-$VERSION.zip" DMG="dist/Condu-$VERSION.dmg" FEED=dist/update.json
rm -f "$ZIP" "$DMG" "$FEED"

sh scripts/check-size.sh "$APP"
sh scripts/check-compat.sh "$APP/Contents/MacOS/Condu"
sh scripts/check-forbidden.sh "$APP"
strings -a "$APP/Contents/MacOS/Condu" | grep -q 'this build has no --e2e' || { echo "FAIL: the app still has the tests' way in" >&2; exit 1; }
codesign --verify --strict --deep "$APP"

# --norsrc: otherwise macOS' own marks on the files go in as "._" files, and whoever unpacks with another tool than
# macOS' gets an app whose seal is broken by them.
ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
mkdir "$WORK/back"
ditto -x -k "$ZIP" "$WORK/back"
codesign --verify --strict --deep "$WORK/back/Condu.app"
rm -rf "$WORK/back"

ln -s /Applications "$WORK/Applications"
hdiutil create -quiet -volname Condu -srcfolder "$WORK" -fs HFS+ -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"

if ! security find-generic-password -s "Condu Update Key" ${CONDU_KEYCHAIN:+"$CONDU_KEYCHAIN"} >/dev/null 2>&1; then
  echo "no feed: there is no key to sign it with (make update-key)"
elif [ -z "$URL" ]; then
  echo "no feed: say where the .zip will lie (make package CONDU_PACKAGE_URL=https://…/Condu-$VERSION.zip)"
else
  # The feed is signed for this file: an address that names another one would send every Condu to the wrong package.
  case "$URL" in
    */"Condu-$VERSION.zip") ;;
    *) echo "FAIL: the address must end in Condu-$VERSION.zip, the file made here" >&2; exit 1 ;;
  esac
  sh scripts/sign-update.sh "$ZIP" "$VERSION" "$URL" > "$FEED"
  # The app's own code looks at it and installs it over a made-up older Condu, so nothing is said here a second time.
  # (A run that finds no such test ends well too: its own line is looked for.)
  SAYS="$(CONDU_FEED="$PWD/$FEED" CONDU_PACKAGE="$PWD/$ZIP" sh scripts/test.sh --no-parallel --filter theFeedJustMadeIsOneThisConduTakes 2>&1)" || true
  if ! echo "$SAYS" | grep -q 'theFeedJustMadeIsOneThisConduTakes.* passed'; then
    echo "$SAYS" >&2
    rm -f "$FEED"
    echo "FAIL: Condu wouldn't take this update. Is the address https, and the public half of the key in Updater.swift (make update-key says it)?" >&2
    exit 1
  fi
  echo "feed: $FEED, signed; this Condu takes it"
fi

for F in "$ZIP" "$DMG"; do
  echo "$F: $(stat -f %z "$F") bytes, SHA-256 $(/usr/bin/openssl dgst -sha256 -r "$F" | cut -c1-64)"
done
