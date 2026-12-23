#!/bin/sh
# Quick Actions for Cove and Preview: quick.sh ACTION FILE…   New files land beside the original; originals are never changed.
# Prints the new file (or the text) on success; a plain sentence on stderr when it can't.
act=$1; shift
S=$(dirname "$(readlink -f "$0")"); PY=$HOME/.local/share/macos-rice/depth/bin/python
free() { # BASE EXT → a name that isn't taken
    p="$1.$2"; n=2; while [ -e "$p" ]; do p="$1 $n.$2"; n=$((n + 1)); done; printf %s "$p"; }
bad=0
one() {
    f=$1; b=${f%.*}; e=${f##*.}
    case $act in
        jpeg|png|webp|avif) x=$act; [ "$x" = jpeg ] && x=jpg; o=$(free "$b" "$x"); magick "$f[0]" -auto-orient $([ "$x" = jpg ] && echo -background white -flatten) -quality 90 "$o" ;;
        left)   o=$(free "$b rotated" "$e"); magick "$f" -auto-orient -rotate -90 "$o" ;;
        right)  o=$(free "$b rotated" "$e"); magick "$f" -auto-orient -rotate 90 "$o" ;;
        half)   o=$(free "$b small" "$e"); magick "$f" -auto-orient -resize 50% "$o" ;;
        clean)  o=$(free "$b clean" "$e"); magick "$f" -auto-orient -strip "$o" ;;
        cutout) o=$(free "$b cutout" png); nice -n 10 "$PY" "$S/cutout.py" "$f" "$o" ;;
        mp3)    o=$(free "$b" mp3); ffmpeg -v error -nostdin -i "$f" -vn -q:a 2 "$o" ;;
        gif)    o=$(free "$b" gif); ffmpeg -v error -nostdin -t 15 -i "$f" -vf "fps=12,scale=640:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" "$o" ;;
        smaller) o=$(free "$b small" mp4); ffmpeg -v error -nostdin -i "$f" -vf "scale='min(1280,iw)':-2" -c:v libx264 -crf 27 -preset veryfast -c:a aac -b:a 128k "$o" ;;
        *) echo "Unknown action" >&2; return 1 ;;
    esac && printf '%s\n' "$o"
}
case $act in
    frame) # VIDEO SECONDS → a picture of that moment
        d=${RICE_SHOTS:-$HOME/Pictures/Screenshots}; mkdir -p "$d"; n=$(basename "$1"); o=$(free "$d/${n%.*} frame" png)
        ffmpeg -v error -nostdin -ss "$2" -i "$1" -frames:v 1 -update 1 "$o" && printf '%s\n' "$o" ;;
    text) for f; do magick "$f[0]" -auto-orient -colorspace gray -resize '200%>' png:- | tesseract - - 2>/dev/null; done ;;
    sum)  sha256sum -- "$@" | cut -c1-64 ;;
    pdf)  o=$(free "$(dirname "$1")/Pictures" pdf); magick "$@" -auto-orient -background white -alpha remove -quality 90 "$o" && printf '%s\n' "$o" ;;
    merge) o=$(free "$(dirname "$1")/Merged" pdf); pdfunite "$@" "$o" && printf '%s\n' "$o" ;;
    sizes) # NAME-per-line of a folder, biggest first: BYTES<tab>PATH
        du -xb --max-depth=1 -a -- "$1" 2>/dev/null | sort -rn | sed 1d | head -60 ;;
    *) for f; do one "$f" || bad=1; done; exit $bad ;;
esac
