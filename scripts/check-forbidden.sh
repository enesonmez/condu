#!/bin/sh
# Condu must never be able to touch the system's files. This looks through
# the source and the built program for the ways an app could: asking for an
# administrator, private frameworks, changing other apps' settings, or
# writing a file without going through FileGate.
set -eu
cd "$(dirname "$0")/.."
FAIL=0
SRC=Sources

deny() { # deny <what it is> <pattern> [files to leave out]
  FOUND=$(grep -rnE "$2" "$SRC" --include='*.swift' | grep -v '// allowed:' | grep -vE "${3:-^$}" || true)
  if [ -n "$FOUND" ]; then
    echo "FAIL: $1" >&2
    echo "$FOUND" >&2
    FAIL=1
  fi
}

deny "asks for an administrator" 'AuthorizationExecuteWithPrivileges|AuthorizationCreate|SMJobBless|SMAppService\.daemon|with administrator privileges|"sudo"|/usr/bin/sudo'
deny "uses a private framework" 'PrivateFrameworks|dlopen\(|dlsym\(|NSClassFromString|_CGS|CGSSetConnection|MRMediaRemote|CBBlueLightClient|DisplayServices|CoreBrightness'
deny "changes another app's settings" 'defaults write|CFPreferencesSetValue|CFPreferencesSetAppValue|UserDefaults\(suiteName'
deny "installs something for the whole Mac" '/Library/LaunchDaemons|/Library/LaunchAgents/|/etc/|kextload|systemextensionsctl|csrutil|spctl|tccutil'
deny "writes a file without FileGate" '\.write\(to(File)?:|createFile\(atPath|createDirectory\(at|removeItem\(at|moveItem\(at|copyItem\(at|replaceItem|FileHandle\(forWritingTo|FileHandle\(forUpdating|fopen\(|trashItem|setAttributes|renamex_np|copyfile\(|(^|[^a-zA-Z.])rename\(|(^|[^a-zA-Z.])unlink\(|(^|[^a-zA-Z.])mkdir\(|OutputStream\(url|OutputStream\(toFileAtPath|(^|[^a-zA-Z.])open\(.*O_(WRONLY|RDWR|CREAT)|createSymbolicLink|linkItem|(^|[^a-zA-Z.])symlink\(' 'Sources/ConduCore/FileGate\.swift'
# A framework that is handed a place to write to writes there itself, past the gate: only the
# converter may do that, and only into a work folder the gate gave it (`FileGate.workFolder`).
deny "lets a framework write a file outside the converter" 'CGImageDestinationCreateWithURL|CGPDFContextCreateWithURL|CGContext\(.*(url|URL)|CGDataConsumer\(url|AVAssetWriter\(|AVAssetExportSession\(|AVAudioFile\(forWriting|ExtAudioFileCreateWithURL|\.outputURL *=' 'Sources/ConduKit/System/Convert\.swift'
deny "runs a program that isn't on the list" 'Process\(\)|Process\.run\(|NSTask|NSUser(Unix|Script|AppleScript|Automator)Task|posix_spawn|system\(|(^|[^a-zA-Z.])popen\(|(^|[^a-zA-Z.])exec[lv][pe]?\(' 'Sources/ConduKit/System/Run\.swift'

deny "asks the internet without going through Net" 'URLSession|URLRequest\(|NSURLConnection|CFHTTP|CFStream|NWConnection|Data\(contentsOf: *URL\(string' 'Sources/ConduKit/System/Net\.swift'

BIN=build/Condu.app/Contents/MacOS/Condu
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
  if codesign -d --entitlements :- "$BIN" 2>/dev/null | grep -qE 'cs\.disable-library-validation|cs\.allow-unsigned-executable-memory|get-task-allow|files\.all'; then
    echo "FAIL: the app asks for an entitlement it must not have" >&2
    FAIL=1
  fi
fi

[ "$FAIL" = 0 ] || exit 1
echo "forbidden: nothing found"
