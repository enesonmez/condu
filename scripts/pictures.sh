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
copy notes/tidy notes
copy todo/tidy todo
copy calendar/with-events calendar
copy calendars/three calendars
copy search/results search
copy search/sum search-sum
copy search/row search-apps
copy ai/all ai
copy shelf/tidy shelf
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
copy first/all first-start
copy settings/window-island settings
for page in general tabs popups keys permissions about; do copy "settings/window-$page" "settings-$page"; done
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

# The tour at the top of the README, from the same pictures (Tests/ConduKitTests/Tour.swift). ffmpeg is needed only
# here; without it the one that is there stays.
if command -v ffmpeg >/dev/null; then
    CONDU_TOUR="$PWD/$from" sh scripts/test.sh --no-parallel --filter 'ConduKitTests\.Tour' >/dev/null
    ffmpeg -v error -y -framerate 25 -i "$from/tour/%04d.png" -filter_complex \
        "split[a][b];[a]palettegen=max_colors=256:stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle" "$to/tour.gif"
else
    echo "pictures: no ffmpeg, so tour.gif stays as it was" >&2
fi
echo "pictures: $(ls "$to" | wc -l | tr -d ' ') files in $to, $(du -sk "$to" | cut -f1) KB"
