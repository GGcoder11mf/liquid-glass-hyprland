#!/bin/sh
# lock-guard.sh SHELL_PID FLAG — runs while the shell's lock screen is up. If the shell crashes or stops
# answering, the session stays locked and hyprlock takes over, so you can always type your password.
R="${RICE_ROOT:-$HOME/.config/hypr/rices/macos}"; pid=$1; flag=$2
: > "$flag"; n=0; bad=0
while sleep 1; do
    [ -e "$flag" ] || exit 0          # properly unlocked
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    n=$((n + 1))
    [ $((n % 5)) = 0 ] || [ "$bad" -gt 0 ] || continue
    s=$(timeout 4 qs ipc --pid "$pid" call lock state 2>/dev/null)
    case $s in
        unlocked) rm -f "$flag"; exit 0 ;;
        locked|locking) bad=0 ;;
        *) bad=$((bad + 1)); [ "$bad" -ge 3 ] && { kill -9 "$pid"; break; } ;;
    esac
done
[ -e "$flag" ] || exit 0
rm -f "$flag"
until hyprlock -c "$R/hyprlock.conf"; do sleep 1; hyprctl version >/dev/null 2>&1 || exit 0; done     # until the right password was typed, or the session is gone
rm -f "$XDG_RUNTIME_DIR/macos-start-locked-$HYPRLAND_INSTANCE_SIGNATURE"      # so the new shell doesn't ask again
WAYLAND_DISPLAY="$WAYLAND_DISPLAY" "$R/scripts/shell.sh"
