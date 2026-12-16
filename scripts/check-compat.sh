#!/bin/sh
# The app must start on every macOS an Apple silicon Mac can run: built for
# macOS 11.0, arm64 only, and linked against nothing that isn't public.
set -eu
cd "$(dirname "$0")/.."
BIN="${1:-build/Condu.app/Contents/MacOS/Condu}"
[ -f "$BIN" ] || { echo "$BIN is missing: run scripts/build-app.sh" >&2; exit 1; }
FAIL=0

ARCHS=$(lipo -archs "$BIN")
[ "$ARCHS" = "arm64" ] || { echo "FAIL: architectures are '$ARCHS', expected arm64 only" >&2; FAIL=1; }

MINOS=$(vtool -show-build "$BIN" | awk '/minos/ {print $2; exit}')
[ "$MINOS" = "11.0" ] || { echo "FAIL: built for macOS $MINOS, expected 11.0" >&2; FAIL=1; }

LIBS=$(otool -L "$BIN" | tail -n +2 | awk '{print $1}')
if echo "$LIBS" | grep -q 'PrivateFrameworks'; then
  echo "FAIL: links a private framework:" >&2
  echo "$LIBS" | grep 'PrivateFrameworks' >&2
  FAIL=1
fi
# Everything it links has to be part of macOS itself: nothing to install, nothing bundled.
OTHER=$(echo "$LIBS" | grep -v -e '^/System/Library/Frameworks/' -e '^/usr/lib/' || true)
[ -z "$OTHER" ] || { echo "FAIL: links outside macOS:" >&2; echo "$OTHER" >&2; FAIL=1; }
# Swift's concurrency library is not in macOS 11: the app must not need it.
if echo "$LIBS" | grep -q 'libswift_Concurrency'; then
  echo "FAIL: needs Swift concurrency, which macOS 11 doesn't have" >&2
  FAIL=1
fi

[ "$FAIL" = 0 ] || exit 1
echo "compat: arm64 only, macOS $MINOS and later, $(echo "$LIBS" | wc -l | tr -d ' ') public libraries"
