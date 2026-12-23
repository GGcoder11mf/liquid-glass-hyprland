#!/bin/sh
# lock.sh [instant] — hypridle's lock command. The shell's lock screen, or hyprlock when that is chosen
# in System Settings or the shell doesn't answer.
R="${RICE_ROOT:-$HOME/.config/hypr/rices/macos}"
P="${MACOS_STATE:-$HOME/.local/state/macos}/prefs.json"
pidof hyprlock >/dev/null && exit 0
if ! grep -q '"lockEngine": *"hyprlock"' "$P" 2>/dev/null; then
    timeout 3 qs -p "$R/shell" ipc call lock "$([ "$1" = instant ] && echo instant || echo lock)" >/dev/null 2>&1
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
        case $(timeout 2 qs -p "$R/shell" ipc call lock state 2>/dev/null) in locked) exit 0;; esac
        sleep 0.1
    done
fi
exec hyprlock -c "$R/hyprlock.conf"
