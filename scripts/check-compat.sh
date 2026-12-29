#!/bin/sh
# The app must start on every Apple silicon Mac: built for macOS 12.0, which
# all of them can run, arm64 only, and linked against nothing that isn't public.
set -eu
cd "$(dirname "$0")/.."
BIN="${1:-build/Condu.app/Contents/MacOS/Condu}"
[ -f "$BIN" ] || { echo "$BIN is missing: run scripts/build-app.sh" >&2; exit 1; }
FAIL=0

ARCHS=$(lipo -archs "$BIN")
[ "$ARCHS" = "arm64" ] || { echo "FAIL: architectures are '$ARCHS', expected arm64 only" >&2; FAIL=1; }

MINOS=$(vtool -show-build "$BIN" | awk '/minos/ {print $2; exit}')
[ "$MINOS" = "12.0" ] || { echo "FAIL: built for macOS $MINOS, expected 12.0" >&2; FAIL=1; }
SDK=$(vtool -show-build "$BIN" | awk '/sdk/ {print $2; exit}') WANT=$(xcrun --sdk macosx --show-sdk-version)
[ "$SDK" = "$WANT" ] || { echo "FAIL: says it was built with the SDK of macOS $SDK, expected $WANT" >&2; FAIL=1; }

LIBS=$(otool -L "$BIN" | tail -n +2 | awk '{print $1}')
if echo "$LIBS" | grep -q 'PrivateFrameworks'; then
  echo "FAIL: links a private framework:" >&2
  echo "$LIBS" | grep 'PrivateFrameworks' >&2
  FAIL=1
fi
# Everything it links has to be part of macOS itself: nothing to install, nothing bundled.
OTHER=$(echo "$LIBS" | grep -v -e '^/System/Library/Frameworks/' -e '^/usr/lib/' || true)
[ -z "$OTHER" ] || { echo "FAIL: links outside macOS:" >&2; echo "$OTHER" >&2; FAIL=1; }
# No async/await (CLAUDE.md): the app must not need Swift's concurrency library.
if echo "$LIBS" | grep -q 'libswift_Concurrency'; then
  echo "FAIL: needs Swift's concurrency library" >&2
  FAIL=1
fi

# With the hardened runtime macOS brings up some of its questions only if the signature says the app may ask. Without
# that it refuses in silence: the button that asks does nothing, and no test with a stand-in sees it.
APP="${BIN%/Contents/MacOS/*}"
MAY=$(codesign -d --entitlements - --xml "$BIN" 2>/dev/null || true)
while read -r SAYS NEEDS; do
  grep -q "$SAYS" "$APP/Contents/Info.plist" || continue
  echo "$MAY" | grep -q "$NEEDS" || { echo "FAIL: $SAYS is in Info.plist, but the signature lacks $NEEDS" >&2; FAIL=1; }
done <<NEEDED
NSAppleEventsUsageDescription com.apple.security.automation.apple-events
NSLocationUsageDescription com.apple.security.personal-information.location
NSMicrophoneUsageDescription com.apple.security.device.audio-input
NSCameraUsageDescription com.apple.security.device.camera
NSContactsUsageDescription com.apple.security.personal-information.addressbook
NSCalendarsUsageDescription com.apple.security.personal-information.calendars
NSPhotoLibraryUsageDescription com.apple.security.personal-information.photos-library
NEEDED

[ "$FAIL" = 0 ] || exit 1
echo "compat: arm64 only, macOS $MINOS and later, $(echo "$LIBS" | wc -l | tr -d ' ') public libraries"
