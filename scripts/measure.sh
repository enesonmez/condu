#!/bin/sh
# What the built app (build/Condu.app, or $1) takes of memory and processor:
# closed, with the Task Manager open, and closed again. It measures and says
# so; no number makes it fail. About six minutes; docs/footprint.md says how to read it.
#
# The numbers are the kernel's own counts for the process (proc_pid_rusage),
# which need no administrator rights: `ps` counts processor time in hundredths
# of a second only, and `powermetrics` wants root. The footprint is what
# Activity Monitor calls memory and what `footprint` prints.
set -eu
cd "$(dirname "$0")/.."
APP="${1:-build/Condu.app}"
OUT=build/measure.tsv
[ -x "$APP/Contents/MacOS/Condu" ] || { echo "measure: no app at $APP (run: make app)" >&2; exit 1; }

pid='' nap=''
work=$(mktemp -d "${TMPDIR:-/tmp}/condu-measure.XXXXXX")
work=$(cd "$work" && pwd -P)
quit() {
  [ -z "$pid" ] || { kill "$pid" && wait "$pid"; } 2>/dev/null || true
  pid=''
}
trap 'quit; [ -z "$nap" ] || kill "$nap" 2>/dev/null || true; rm -rf "$work"' EXIT
trap 'exit 130' INT TERM HUP

# In the background, so that an interruption is heeded at once.
rest() { sleep "$1" & nap=$!; wait "$nap"; nap=''; }

# start <name> [arguments]: a Condu of its own: no key, clipboard or data of the user's.
start() {
  mkdir -p "$work/$1"
  printf '[search]\nhotkey = ""\n[screenshots]\nhotkey = ""\n' > "$work/$1/config.toml"
  data="$work/$1"; shift
  TMPDIR="$work" CONDU_PASTEBOARD="dev.condu.measure.$$" "$APP/Contents/MacOS/Condu" --data-dir "$data" "$@" >/dev/null 2>&1 &
  pid=$!
}

# Clock, processor time (s), wake-ups, footprint and its peak (MB). Not the "package idle" wake-ups, which are what
# `top` calls idlew: on Apple Silicon they stay near 0.
counts() {
  python3 -I - "$pid" <<'PY'
import ctypes, sys, time
lib = ctypes.CDLL(None)
base = (ctypes.c_uint32 * 2)()
lib.mach_timebase_info(base)
info = (ctypes.c_uint64 * 64)()  # rusage_info_v4: a 16-byte id, then 64-bit fields
if lib.proc_pid_rusage(int(sys.argv[1]), 4, info) != 0:
    sys.exit("measure: Condu is not running (any more)")
cpu = (info[2] + info[3]) * base[0] / base[1] / 1e9
print("%.3f %.6f %d %.1f %.1f" % (time.time(), cpu, info[5], info[9] / 2**20, info[30] / 2**20))
PY
}

# measure <seconds> <state>
measure() {
  before=$(counts)
  rest "$1"
  after=$(counts)
  rss=$(ps -o rss= -p "$pid")
  threads=$(ps -M -p "$pid" | tail -n +2 | wc -l)
  echo "$before $after $rss $threads" | awk -v state="$2" -v OFS='\t' '{
    s = $6 - $1
    print state, sprintf("%.0f", s), $9, $10, sprintf("%.1f", $11 / 1024), sprintf("%.3f", $7 - $2),
      sprintf("%.2f", ($7 - $2) / s * 100), sprintf("%.1f", ($8 - $3) / s), $12 }' >> "$OUT"
  tail -1 "$OUT" | awk -F '\t' "$ROW"
}
ROW='{ printf "%-34s %4s %9s %7s %9s %7s %6s %7s %8s\n", $1, $2, $3, $4, $5, $6, $7, $8, $9 }'

# ask <a line of JSON>: over the tests' socket.
ask() {
  printf '%s\n' "$1" | nc -U -w 2 "$data/s" | grep -q '"ok":true' || { echo "measure: Condu did not answer $1" >&2; exit 1; }
}

echo "For about six minutes a second island stands at the top of the screen, and opens"
echo "once by itself. Keep the pointer away from it. Your own Condu is left alone."
echo
printf 'state\tseconds\tfootprint_mb\tpeak_mb\tresident_mb\tcpu_s\tcpu_percent\twakeups_per_s\tthreads\n' > "$OUT"
echo "state	secs	footprint	peak	resident	cpu s	cpu %	wakes/s	threads" | awk -F '\t' "$ROW"

# The real app. Screen time (a look every 15 s) and the clipboard's counter are on, as they come.
start real
rest 20
measure 60 "closed"
quit

# A tab is opened from outside only over the tests' socket, and then every adapter is a stand-in:
# the island, the drawing and the timers are real, the look at the Mac is not. So these are a floor.
start scripted --e2e "$work/scripted/s"
rest 20
ask '{"cmd":"service","processes":{"apps":[{"path":"/System/Applications/Calendar.app","cpuMs":300,"memoryMB":400},{"path":"/System/Applications/Mail.app","cpuMs":200,"memoryMB":300},{"path":"/System/Applications/Notes.app","cpuMs":100,"memoryMB":200},{"path":"/System/Applications/Music.app","cpuMs":50,"memoryMB":150},{"path":"/System/Applications/Maps.app","cpuMs":20,"memoryMB":100},{"path":"/System/Applications/Photos.app","cpuMs":10,"memoryMB":90}]}}'
measure 60 "scripted: closed"
ask '{"cmd":"open","tab":"taskmgr"}'
rest 5
measure 60 "scripted: Task Manager open"
ask '{"cmd":"close"}'
rest 60
measure 60 "scripted: closed for a minute"

echo
echo "MB are 1024 x 1024 bytes; cpu % is of one core. Also in $OUT."
