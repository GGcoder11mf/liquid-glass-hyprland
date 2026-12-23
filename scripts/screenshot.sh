#!/usr/bin/env bash
# macOS-style screenshots.  screenshot.sh screen|area|window|edit [copy]
#   ⇧⌘3 screen · ⇧⌘4 area · ⇧⌘5 area → annotate (satty) · add ⌃ to also copy it
# Every capture (including copied ones and marked-up ones) is saved in ~/Pictures/Screenshots.
mode="${1:-screen}"; copy="$2"
pics="$(xdg-user-dir PICTURES 2>/dev/null)"; [ -d "$pics" ] || pics="$HOME/Pictures"
dir="$pics/Screenshots"
mkdir -p "$dir"
file="$dir/Screenshot $(date '+%Y-%m-%d at %H.%M.%S').png"
case "$mode" in
    screen) mon=$(hyprctl monitors -j | python3 -c "import json,sys;print(next(m['name'] for m in json.load(sys.stdin) if m['focused']))"); geo=(-o "$mon") ;;
    area)   g=$(slurp -d -b '#00000040' -c '#ffffffcc' -w 1) || exit 0; geo=(-g "$g") ;;
    window) g=$(hyprctl activewindow -j | python3 -c "import json,sys;w=json.load(sys.stdin);print(f\"{w['at'][0]},{w['at'][1]} {w['size'][0]}x{w['size'][1]}\")") || exit 0; geo=(-g "$g") ;;
    edit)   g=$(slurp -d -b '#00000040' -c '#ffffffcc' -w 1) || exit 0
            grim -g "$g" - | satty --filename - --output-filename "$file" --early-exit --copy-command wl-copy; exit 0 ;;
esac
if [ "$copy" = copy ]; then
    grim "${geo[@]}" "$file" && wl-copy --type image/png < "$file" &&
        notify-send -a Screenshot -i "$file" "Screenshot copied" "Also saved to Screenshots as $(basename "$file")" 2>/dev/null
else
    grim "${geo[@]}" "$file" && notify-send -a Screenshot -i "$file" "Screenshot" "$(basename "$file")" 2>/dev/null
fi
# shutter sound if available
command -v pw-play >/dev/null && [ -f /usr/share/sounds/freedesktop/stereo/camera-shutter.oga ] && pw-play /usr/share/sounds/freedesktop/stereo/camera-shutter.oga 2>/dev/null &
