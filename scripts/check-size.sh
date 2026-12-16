#!/bin/sh
# The app must stay under 10 MB. Counted as the files' own sizes, which is
# what a download holds, and as the space taken on disk.
set -eu
cd "$(dirname "$0")/.."
APP="${1:-build/Condu.app}"
LIMIT_KB=10240
[ -d "$APP" ] || { echo "$APP is missing: run scripts/build-app.sh" >&2; exit 1; }
BYTES=$(find "$APP" -type f -exec stat -f %z {} + | awk '{s+=$1} END {print s}')
DISK_KB=$(du -sk "$APP" | cut -f1)
KB=$((BYTES / 1024))
echo "size: $KB KB in files, $DISK_KB KB on disk (limit $LIMIT_KB KB)"
if [ "$KB" -gt "$LIMIT_KB" ] || [ "$DISK_KB" -gt "$LIMIT_KB" ]; then
  echo "FAIL: over the 10 MB limit" >&2
  exit 1
fi
