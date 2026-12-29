#!/bin/sh
# Builds build/Condu.app: the release binary for Apple silicon, its
# resources, and a signature (no account needed): with the certificate
# `make signing` made, if there is one, so macOS keeps the permissions given
# to Condu from build to build; otherwise ad hoc. CONDU_SIGN=- asks for ad hoc.
# Signed for Apple's notary (CONDU_NOTARY=1, scripts/package.sh) it also gets
# Apple's time stamp, which needs the internet.
# scripts/package.sh names another place for the app, and more flags for the
# compiler after it.
set -eu
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^public let conduVersion = "\(.*\)"$/\1/p' Sources/ConduCore/Version.swift)"
APP="${1:-build/Condu.app}"
[ $# = 0 ] || shift

# A program, not a library: nobody links against it, so the list of names it would offer (a fifth of the file) is left out.
set -- -c release --arch arm64 -Xswiftc -Osize -Xswiftc -gnone -Xlinker -no_exported_symbols "$@"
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
# With Xcode 27 SwiftPM writes the oldest macOS where the SDK's number belongs, and macOS treats an app by that number.
MINOS="$(vtool -show-build "$APP/Contents/MacOS/Condu" | awk '/minos/ {print $2; exit}')"
vtool -set-build-version macos "$MINOS" "$(xcrun --sdk macosx --show-sdk-version)" -replace \
  -output "$APP/Contents/MacOS/Condu" "$APP/Contents/MacOS/Condu" 2>/dev/null
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"
cp -R Resources/lang "$APP/Contents/Resources/lang"
[ -d Resources/brands ] && cp -R Resources/brands "$APP/Contents/Resources/brands"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# The licences ask for their texts to go with every copy of the app. (Missing, the build stops here.)
cp LICENSE THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"

OWN="Condu Local Signing"
SIGN="${CONDU_SIGN:-}"
if [ -z "$SIGN" ]; then
  # By its fingerprint: a name could be there twice. (macOS counts it as "not trusted", which signing doesn't mind.)
  SIGN="$(security find-identity -p codesigning | sed -n "s/^ *[0-9]*) \([0-9A-F]\{40\}\) \"$OWN\".*/\1/p" | head -1)"
fi
HOW="signed with \"${CONDU_SIGN:-$OWN}\""
[ "${SIGN:--}" != "-" ] || { SIGN=-; HOW="signed ad hoc"; }
codesign --force --sign "$SIGN" ${CONDU_NOTARY:+--timestamp} --options runtime --entitlements Resources/Condu.entitlements "$APP" 2>/dev/null ||
  { echo "build failed: codesign couldn't sign ($HOW); CONDU_SIGN=- make app signs ad hoc" >&2; exit 1; }
codesign --verify --strict "$APP"
echo "built $APP ($VERSION), $(du -sk "$APP" | cut -f1) KB, $HOW"
