#!/bin/sh
# Runs the tests. With only the Command Line Tools installed (no Xcode),
# Swift Testing is found by naming its folder; with Xcode nothing is needed.
set -eu
cd "$(dirname "$0")/.."
FLAGS=""
case "$(xcode-select -p 2>/dev/null)" in
  */CommandLineTools)
    FW=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
    LIB=/Library/Developer/CommandLineTools/Library/Developer/usr/lib
    FLAGS="-Xswiftc -F -Xswiftc $FW -Xlinker -F -Xlinker $FW -Xlinker -rpath -Xlinker $FW -Xlinker -L -Xlinker $LIB -Xlinker -rpath -Xlinker $LIB"
    ;;
esac
# shellcheck disable=SC2086
exec swift test $FLAGS "$@"
