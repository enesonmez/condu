#!/bin/sh
# Copies the pictures the README shows from build/shots (drawn by the app's
# own drawing tests, with made-up content) into docs/pictures.
# Run `make shots` first; `make pictures` does both.
set -eu
cd "$(dirname "$0")/.."
from=build/shots
to=docs/pictures
[ -d "$from" ] || { echo "pictures: no $from; run make shots first" >&2; exit 1; }
mkdir -p "$to"
copy() {
    [ -f "$from/$1.png" ] || { echo "pictures: $from/$1.png is missing" >&2; exit 1; }
    cp "$from/$1.png" "$to/$2.png"
}
copy notes/some notes
copy todo/some todo
copy calendar/with-calendars calendar
copy calendars/three calendars
copy search/results search
copy search/sum search-sum
copy ai/all ai
copy shelf/files shelf
copy clipboard/all clipboard
copy weather/report widgets
copy wallpapers/chosen wallpapers
copy widgets/closed-notch timer-closed
copy popups/notch-2 popup
copy themes/light theme-light
copy themes/ocean theme-ocean
echo "pictures: $(ls "$to" | wc -l | tr -d ' ') files in $to, $(du -sk "$to" | cut -f1) KB"
