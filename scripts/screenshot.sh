#!/usr/bin/env bash
# macOS-style screenshots.  screenshot.sh screen|area|window|edit|geo [copy | "X,Y WxH"]
#   ⇧⌘3 screen · ⇧⌘4 area · ⇧⌘5 the capture toolbar (shell/modules/Capture.qml) · add ⌃ to also copy it
# Every capture (including copied ones and marked-up ones) is saved in ~/Pictures/Screenshots; the shell then shows it as a
# thumbnail in the corner. The toolbar sets: CAP_DIR, CAP_CURSOR=1, CAP_ROUND=radius (a window, on transparency with its shadow)
mode="${1:-screen}"; copy="$2"
pics="$(xdg-user-dir PICTURES 2>/dev/null)"; [ -d "$pics" ] || pics="$HOME/Pictures"
dir="${CAP_DIR:-$pics/Screenshots}"
mkdir -p "$dir"
file="$dir/Screenshot $(date '+%Y-%m-%d at %H.%M.%S').png"
opt=(); [ -n "$CAP_CURSOR" ] && opt+=(-c)
case "$mode" in
    screen) mon=$(hyprctl monitors -j | python3 -c "import json,sys;print(next(m['name'] for m in json.load(sys.stdin) if m['focused']))"); geo=(-o "$mon") ;;
    area)   g=$(slurp -d -b '#00000040' -c '#ffffffcc' -w 1) || exit 0; geo=(-g "$g") ;;
    geo)    geo=(-g "$2"); copy="$3" ;;
    window) g=$(hyprctl activewindow -j | python3 -c "import json,sys;w=json.load(sys.stdin);print(f\"{w['at'][0]},{w['at'][1]} {w['size'][0]}x{w['size'][1]}\")") || exit 0; geo=(-g "$g") ;;
    edit)   g=$(slurp -d -b '#00000040' -c '#ffffffcc' -w 1) || exit 0
            grim -g "$g" - | satty --filename - --output-filename "$file" --early-exit --copy-command wl-copy; exit 0 ;;
esac
grim "${opt[@]}" "${geo[@]}" "$file" || exit 1
if [ -n "$CAP_ROUND" ]; then
    read -r w h < <(magick identify -format '%w %h' "$file")
    magick "$file" -alpha set \( -size "${w}x$h" xc:black -fill white -draw "roundrectangle 0,0 $((w-1)),$((h-1)) $CAP_ROUND,$CAP_ROUND" -alpha off \) -compose CopyOpacity -composite \
        \( +clone -background black -shadow 45x22+0+16 \) +swap -compose over -background none -layers merge +repage "$file.tmp.png" && mv "$file.tmp.png" "$file"
fi
[ "$copy" = copy ] && wl-copy --type image/png < "$file"
printf '%s\n' "$file" "$(date +%s%3N)" "$copy" > "${MACOS_STATE:-$HOME/.local/state/macos}/shot"       # the shell watches this
# shutter sound if available
[ -z "$MACOS_TEST" ] && command -v pw-play >/dev/null && [ -f /usr/share/sounds/freedesktop/stereo/camera-shutter.oga ] && pw-play /usr/share/sounds/freedesktop/stereo/camera-shutter.oga 2>/dev/null &
