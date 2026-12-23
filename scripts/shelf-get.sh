#!/usr/bin/env bash
# A picture dragged from a web page onto the shelf: fetch it and print where it is. Prints nothing if it is not a picture.
D="${XDG_CACHE_HOME:-$HOME/.cache}/macos-rice/shelf"; mkdir -p "$D"
find "$D" -mindepth 1 -maxdepth 1 -type d -mtime +7 -exec rm -rf {} + 2>/dev/null
T=$(mktemp -d "$D/XXXXXX") || exit 1
if curl -fsSL --proto '=http,https' --proto-redir '=http,https' --max-time 25 --max-filesize 60000000 -A 'Mozilla/5.0' -o "$T/f" -- "$1"; then
    case "$(file -b --mime-type "$T/f")" in
        image/jpeg) x=jpg;; image/png) x=png;; image/webp) x=webp;; image/gif) x=gif;; image/avif) x=avif;; image/svg+xml) x=svg;; image/bmp) x=bmp;; *) x=;;
    esac
    if [ -n "$x" ]; then
        n=${1%%[?#]*}; n=${n##*/}; n=$(printf %b "${n//%/\\x}" | tr -cd '[:alnum:] ._-' | cut -c1-80); n=${n%.*}; n=${n#.}
        mv "$T/f" "$T/${n:-Picture}.$x" && echo "$T/${n:-Picture}.$x"; exit
    fi
fi
rm -rf "$T"
