#!/bin/sh
# Builds build/Condu.app: the release binary for Apple silicon, its
# resources, and an ad-hoc signature (no account needed).
set -eu
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^public let conduVersion = "\(.*\)"$/\1/p' Sources/ConduCore/Version.swift)"
APP=build/Condu.app

FLAGS="-c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone"
# shellcheck disable=SC2086
swift build $FLAGS 2>&1 | grep -v '^\[' || true

# Where the program lands depends on the toolchain's build system: the native
# one writes .build/arm64-apple-macosx/release, XCBuild (used for --arch by
# older toolchains) .build/apple/Products/Release, and Swift Build (newer
# toolchains) .build/out/Products/Release. SwiftPM's own answer is looked at
# too. Of the copies found, the newest is the one just built: an older one can
# be left over from another toolchain.
# shellcheck disable=SC2086
SHOWN="$(swift build $FLAGS --show-bin-path 2>/dev/null || true)"
BIN=""
for DIR in "$SHOWN" .build/arm64-apple-macosx/release .build/apple/Products/Release .build/out/Products/Release; do
  [ -n "$DIR" ] && [ -x "$DIR/Condu" ] && [ -f "$DIR/Condu" ] || continue
  if [ -z "$BIN" ] || [ "$DIR/Condu" -nt "$BIN" ]; then BIN="$DIR/Condu"; fi
done
[ -n "$BIN" ] || { echo "build failed: no Condu program under .build (looked in ${SHOWN:+$SHOWN, }.build/arm64-apple-macosx/release, .build/apple/Products/Release, .build/out/Products/Release)" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Condu"
strip -x "$APP/Contents/MacOS/Condu"
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp -R Resources/lang "$APP/Contents/Resources/lang"
[ -d Resources/brands ] && cp -R Resources/brands "$APP/Contents/Resources/brands"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# The licences ask for their texts to go with every copy of the app. (Missing, the build stops here.)
cp LICENSE THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --sign - --options runtime --entitlements Resources/Condu.entitlements "$APP" 2>/dev/null
codesign --verify --strict "$APP"
echo "built $APP ($VERSION), $(du -sk "$APP" | cut -f1) KB"
