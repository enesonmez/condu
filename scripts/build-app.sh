#!/bin/sh
# Builds build/Condu.app: the release binary for Apple silicon, its
# resources, and an ad-hoc signature (no account needed).
set -eu
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^public let conduVersion = "\(.*\)"$/\1/p' Sources/ConduCore/Version.swift)"
APP=build/Condu.app

set -- -c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone
# A build that fails stops here: the program of an earlier build is still there and must not be packed instead.
swift build "$@"
# Where the program lands depends on the toolchain's build system, so SwiftPM
# is asked; a folder of another build system may hold an older one.
BIN="$(swift build "$@" --show-bin-path)/Condu"
[ -x "$BIN" ] || { echo "build failed: $BIN is missing" >&2; exit 1; }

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
