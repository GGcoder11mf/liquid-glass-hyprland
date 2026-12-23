#!/usr/bin/env bash
# (Re)start the macOS rice. Safe to run repeatedly.
#   start.sh          everything (other shells off, session services, theme, the shell)
#   start.sh boot     everything but the shell (login/locker started it, locked)
#   start.sh shell    only restart the shell (menu bar, Dock, panels)
R="$HOME/.config/hypr/rices/macos"
RICES="$HOME/.config/hypr/rices"
mkdir -p "$HOME/.local/state/macos" "$R/generated" "$HOME/Pictures/Screenshots"

stop_shell() {
    # SIGKILL by Quickshell's own instance list: a clean quit can crash in plugin teardown and relaunch
    for pid in $(qs -p "$R/shell" list 2>/dev/null | awk '/Process ID/ {print $3}'); do kill -9 "$pid" 2>/dev/null; done
    pkill -f "hypridle -c $R/" 2>/dev/null
    for _ in $(seq 30); do qs -p "$R/shell" list 2>/dev/null | grep -q "Process ID" || break; sleep 0.1; done
}
start_shell() { qs -p "$R/shell" -d >/dev/null 2>&1; }

if [ "$1" = shell ]; then stop_shell; start_shell; exit 0; fi

# ── other shells / rices off ──
qs -c caelestia kill >/dev/null 2>&1
pkill -f "waybar -c $RICES/"; pkill -x mako; pkill -x swaybg; pkill -x swaync; pkill -x dunst
pkill -f "hypridle -c $RICES/"
for d in "$RICES"/*/shell; do
    [ "$d" = "$R/shell" ] || [ ! -d "$d" ] && continue
    for pid in $(qs -p "$d" list 2>/dev/null | awk '/Process ID/ {print $3}'); do kill -9 "$pid" 2>/dev/null; done
done
[ "$1" = boot ] || stop_shell

# ── Liquid Glass lens shader (overrides Hyprland's acrylicfinish.frag for this rice only) ──
hyprctl reloadshaders "$R/shaders/hypr" >/dev/null 2>&1

# ── plugins (Hyprland loads them from liquidglass.lua / titlebars.lua; make sure they match this Hyprland) ──
"$R/scripts/plugins.sh" check >/dev/null 2>&1 &

# ── session essentials (only if missing) ──
pgrep -f polkit-gnome-authentication-agent-1 >/dev/null || /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 >/dev/null 2>&1 &
pgrep -f "wl-paste --type text"  >/dev/null || wl-paste --type text  --watch cliphist store &
pgrep -f "wl-paste --type image" >/dev/null || wl-paste --type image --watch cliphist store &
pgrep -x gnome-keyring-d >/dev/null || gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1 &
pgrep -x mpris-proxy >/dev/null || mpris-proxy >/dev/null 2>&1 &

# the file manager stays loaded in the background, so its first window opens as fast as the next ones
if [ -x "$HOME/.local/bin/rice-cove" ]; then pgrep -x rice-cove >/dev/null || "$HOME/.local/bin/rice-cove" --daemon >/dev/null 2>&1 &
else pgrep -f "dolphin --daemon" >/dev/null || dolphin --daemon >/dev/null 2>&1 & fi

# alarms, timers and calendar reminders ring even when Clock is closed
[ -x "$HOME/.local/bin/rice-suite" ] && { pgrep -f "rice-suite clock --daemon" >/dev/null || "$HOME/.local/bin/rice-suite" clock --daemon >/dev/null 2>&1 & }

# ── look: cursor, icons, GTK ──
hyprctl setcursor WhiteSur-cursors 24 >/dev/null 2>&1
gsettings set org.gnome.desktop.interface cursor-theme WhiteSur-cursors 2>/dev/null
gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null
gsettings set org.gnome.desktop.interface icon-theme WhiteSur-dark 2>/dev/null
dark=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1])).get('dark',True))" "$HOME/.local/state/macos/prefs.json" 2>/dev/null || echo True)
if [ "$dark" = False ]; then scheme=prefer-light; gtk=WhiteSur-Light; else scheme=prefer-dark; gtk=WhiteSur-Dark; fi
gsettings set org.gnome.desktop.interface color-scheme "$scheme" 2>/dev/null
[ -d "$HOME/.themes/$gtk" ] && gsettings set org.gnome.desktop.interface gtk-theme "$gtk" 2>/dev/null

# ── the shell (menu bar, Dock, wallpaper, notifications, every panel; it also runs hypridle) ──
[ "$1" = boot ] || start_shell
disown -a
