#!/bin/sh
# Condu must never be able to touch the system's files. This looks through
# the source and the built program for the ways an app could: asking for an
# administrator, private frameworks, changing other apps' settings, or
# writing a file without going through FileGate.
set -eu
cd "$(dirname "$0")/.."
FAIL=0
SRC=Sources

deny() { # deny <what it is> <pattern> [the file to leave out]
  # The file is left out by the name the line was found in; naming it in a comment does not excuse a line.
  FOUND=$(grep -rnE "$2" "$SRC" --include='*.swift' | grep -v '// allowed:' | grep -vE "^(${3:-no file}):" || true)
  if [ -n "$FOUND" ]; then
    echo "FAIL: $1" >&2
    echo "$FOUND" >&2
    FAIL=1
  fi
}

deny "asks for an administrator" 'AuthorizationExecuteWithPrivileges|AuthorizationCreate|SMJobBless|SMAppService\.daemon|with administrator privileges|"sudo"|/usr/bin/sudo'
deny "uses a private framework" 'PrivateFrameworks|dlopen\(|dlsym\(|NSClassFromString|NSSelectorFromString|@_silgen_name|CFBundleGet(Function|Data)Pointer|_CGS|CGSMain|CGSSetConnection|MRMediaRemote|CBBlueLightClient|DisplayServices|CoreBrightness'
deny "changes another app's settings" 'defaults write|CFPreferencesSet|setPersistentDomain|UserDefaults\(suiteName|UserDefaults\.standard($|[^.]|\.(set|remove|register))'
deny "installs something for the whole Mac" '/Library/LaunchDaemons|/Library/LaunchAgents/|/etc/|kextload|systemextensionsctl|csrutil|spctl|tccutil'
deny "writes a file without FileGate" '\.write\(to(File)?:|createFile\(atPath|createDirectory\(at|removeItem\(at|moveItem\(at|copyItem\(at|replaceItem|FileHandle\(forWriting|FileHandle\(forUpdating|\.recycle\(|sqlite3_open\(|SQLITE_OPEN_(READWRITE|CREATE)|ftruncate\(|(^|[^a-zA-Z.]|Darwin\.)(creat|setxattr|removexattr|rmdir)\(|fopen\(|trashItem|setAttributes|renamex_np|copyfile\(|(^|[^a-zA-Z.]|Darwin\.)rename\(|(^|[^a-zA-Z.]|Darwin\.)unlink\(|(^|[^a-zA-Z.]|Darwin\.)mkdir\(|OutputStream\(url|OutputStream\(toFileAtPath|(^|[^a-zA-Z.]|Darwin\.)open\(.*O_(WRONLY|RDWR|CREAT)|createSymbolicLink|linkItem|(^|[^a-zA-Z.]|Darwin\.)symlink\(' 'Sources/ConduCore/FileGate\.swift'
# A framework that is handed a place to write to writes there itself, past the gate: only the
# converter may do that, and only into a work folder the gate gave it (`FileGate.workFolder`).
deny "lets a framework write a file outside the converter" 'CGImageDestinationCreateWithURL|CGPDFContextCreateWithURL|CGContext\(.*(url|URL)|CGDataConsumer\(url|AVAssetWriter\(|AVAssetExportSession\(|AVAudioFile\(forWriting|ExtAudioFileCreateWithURL|\.outputURL *=' 'Sources/ConduKit/System/Convert\.swift'
deny "runs a program that isn't on the list" 'Process\(\)|Process\.(run|init)\(|: *Process\b|do shell script|(^|[^a-zA-Z.]|Darwin\.)v?fork\(|NSTask|NSUser(Unix|Script|AppleScript|Automator)Task|posix_spawn|system\(|(^|[^a-zA-Z.])popen\(|(^|[^a-zA-Z.]|Darwin\.)exec[lv][pe]?\(' 'Sources/ConduKit/System/Run\.swift'

deny "asks the internet without going through Net" 'URLSession|URLRequest\(|NSURLConnection|CFHTTP|CFStream|NWConnection|import (WebKit|Network)|contentsOf: *URL\(string|socket\((AF|PF)_INET' 'Sources/ConduKit/System/Net\.swift'
# The same for calls whose names a function of Condu's own may well have (truncate, chmod): only calls count.
NAMES='truncate|unlinkat|renameat|renameatx_np|openat|mkdirat|clonefile|f?chmod'
FOUND=$(grep -rnE "(^|[^a-zA-Z.]|Darwin\.)($NAMES)\(" "$SRC" --include='*.swift' | grep -v '// allowed:' |
  grep -vE '^Sources/ConduCore/FileGate\.swift:' | grep -vE "func ($NAMES)\(" || true)
if [ -n "$FOUND" ]; then
  echo "FAIL: writes a file without FileGate" >&2
  echo "$FOUND" >&2
  FAIL=1
fi
# The gate opens Condu's own app to writing for the updater alone, while it puts an update in place.
deny "opens its own app to writing" 'grantOwnBundle\(' 'Sources/ConduKit/System/Updater\.swift|Sources/ConduCore/FileGate\.swift'

# Rule 9: AppKit only, and nothing that has to be fetched.
deny "uses SwiftUI" 'import SwiftUI'
if grep -q '\.package(' Package.swift; then
  echo "FAIL: Package.swift names a dependency" >&2
  FAIL=1
fi

BIN="${1:-build/Condu.app}/Contents/MacOS/Condu"
if [ -f "$BIN" ]; then
  if strings -a "$BIN" | grep -qE 'PrivateFrameworks|AuthorizationExecuteWithPrivileges|SMJobBless'; then
    echo "FAIL: the built program names a private framework or an administrator call" >&2
    FAIL=1
  fi
  # A path from the Mac it was built on (#filePath) would go out with every copy, the builder's name in it.
  if strings -a "$BIN" | grep -q '/Users/'; then
    echo "FAIL: the built program holds a path of the Mac it was built on" >&2
    FAIL=1
  fi
  if codesign -d --entitlements :- "$BIN" 2>/dev/null | grep -qE 'com\.apple\.security\.cs\.|get-task-allow|files\.all'; then
    echo "FAIL: the app asks for an entitlement it must not have" >&2
    FAIL=1
  fi
fi

[ "$FAIL" = 0 ] || exit 1
echo "forbidden: nothing found"
