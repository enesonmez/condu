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
copy search/row search-apps
copy ai/all ai
copy shelf/files shelf
copy clipboard/all clipboard
copy weather/report widgets
copy wallpapers/chosen wallpapers
copy tools/ready tools
copy widgets/closed-notch timer-closed
copy music/lyrics music
copy music/closed-notch-title music-closed
copy controls/tiles controls
copy controls/wifi controls-wifi
copy taskmgr/by-cpu taskmgr
copy screentime/today screentime
copy notifications/some notifications
copy popups/notch-2 popup
copy themes/wallpaper theme-wallpaper
copy themes/glass theme-glass
copy themes/mono theme-mono
copy themes/black theme-black
copy themes/graphite theme-graphite
copy themes/light theme-light
copy themes/ocean theme-ocean
copy themes/forest theme-forest
copy themes/sunset theme-sunset
copy themes/rose theme-rose
copy themes/violet theme-violet
echo "pictures: $(ls "$to" | wc -l | tr -d ' ') files in $to, $(du -sk "$to" | cut -f1) KB"
