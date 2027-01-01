#!/bin/sh
# Makes what is handed out: dist/Condu-<version>.zip, which is also what an
# update fetches, dist/Condu.dmg, to drag into Applications (one name for
# every version, so that the README's button always finds the newest), and,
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
#
# With a "Developer ID Application" certificate in the keychain (it comes with
# the Apple Developer Program) both packages are signed with it and sent to
# Apple's notary, and Apple's ticket is put on them: macOS then opens a
# downloaded Condu without "Open Anyway". That needs Xcode, and once, by you:
#
#   xcrun notarytool store-credentials condu-notary
#
# Without the certificate they are made as before, and it says so.
set -eu
cd "$(dirname "$0")/.."
WORK=build/package
APP="$WORK/Condu.app"
URL="${CONDU_PACKAGE_URL:-}"

# Apple's own certificate, by its fingerprint; one that ran out is left aside (-v).
ID="$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\) "Developer ID Application: .*/\1/p' | head -1)"

# Sends a package to Apple and waits for the answer. (notarytool ends well when Apple says no: what it says is looked at.)
notarise() {
  echo "notary: sending $1 to Apple"
  ANSWER="$WORK.answer"
  xcrun notarytool submit "$1" --keychain-profile condu-notary --wait --timeout 1h --output-format plist > "$ANSWER" || true
  STATUS="$(plutil -extract status raw -o - "$ANSWER" 2>/dev/null)" || STATUS="no answer"
  if [ "$STATUS" != Accepted ]; then
    echo "FAIL: Apple's notary: $STATUS ($1)" >&2
    SENT="$(plutil -extract id raw -o - "$ANSWER" 2>/dev/null)" && xcrun notarytool log "$SENT" --keychain-profile condu-notary >&2
    # Nothing that looks ready to be handed out stays behind.
    rm -f "$ZIP" "$DMG"
    echo "No answer at all? xcrun notarytool store-credentials condu-notary" >&2
    exit 1
  fi
  rm -f "$ANSWER"
}

rm -rf "$WORK"
mkdir -p "$WORK" dist
# (Its build files apart too: the next `make app` then has nothing to build again.)
CONDU_SIGN="${ID:-${CONDU_SIGN:-}}" CONDU_NOTARY="${ID:+1}" sh scripts/build-app.sh "$APP" -Xswiftc -DSHIP --scratch-path .build/ship
VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")"
ZIP="dist/Condu-$VERSION.zip" DMG=dist/Condu.dmg FEED=dist/update.json
rm -f "$ZIP" "$DMG" "$FEED"

sh scripts/check-size.sh "$APP"
sh scripts/check-compat.sh "$APP/Contents/MacOS/Condu"
sh scripts/check-forbidden.sh "$APP"
strings -a "$APP/Contents/MacOS/Condu" | grep -q 'this build has no --e2e' || { echo "FAIL: the app still has the tests' way in" >&2; exit 1; }
codesign --verify --strict --deep "$APP"

# --norsrc: otherwise macOS' own marks on the files go in as "._" files, and whoever unpacks with another tool than
# macOS' gets an app whose seal is broken by them.
ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
if [ -n "$ID" ]; then
  # The ticket goes onto the app, a .zip can't carry one: so packed once for Apple, and again with the ticket in it.
  notarise "$ZIP"
  xcrun stapler staple -q "$APP"
  rm -f "$ZIP"
  ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
fi
mkdir "$WORK/back"
ditto -x -k "$ZIP" "$WORK/back"
codesign --verify --strict --deep "$WORK/back/Condu.app"
rm -rf "$WORK/back"

ln -s /Applications "$WORK/Applications"
# How its window looks (scripts/make-dmg-window.sh).
mkdir "$WORK/.background"
cp scripts/dmg/ground.tiff "$WORK/.background/"
cp scripts/dmg/DS_Store "$WORK/.DS_Store"
hdiutil create -quiet -volname Condu -srcfolder "$WORK" -fs HFS+ -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"
if [ -n "$ID" ]; then
  codesign --sign "$ID" --timestamp "$DMG"
  notarise "$DMG"
  xcrun stapler staple -q "$DMG"
  # What macOS says of both on another Mac.
  spctl --assess --type execute "$APP"
  spctl --assess --type open --context context:primary-signature "$DMG"
  echo "notary: Apple's ticket is on the app and on the .dmg"
else
  echo "not notarised: no \"Developer ID Application\" certificate in the keychain; macOS will ask for \"Open Anyway\""
fi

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
  BRINGS="$(python3 scripts/update-news.py "$VERSION")"
  [ -n "$BRINGS" ] || echo "feed: nothing is told of $VERSION before it is installed (News.swift is about another version)"
  sh scripts/sign-update.sh "$ZIP" "$VERSION" "$URL" "$BRINGS" > "$FEED"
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
