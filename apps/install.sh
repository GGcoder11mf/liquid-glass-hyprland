#!/usr/bin/env bash
# Build and install the rice's own apps for this user (nothing outside your home folder).
# Programs go to ~/.local/bin/rice-*, icons and launchers to ~/.local/share.
#   install.sh             your default apps stay as they are
#   install.sh --defaults  also open folders, text, pictures, PDFs, video, music and calendars with these apps
#                          (never the web browser: that switch is in Ripple's Settings)
# Folders, the Trash and the Open and Save panels of other apps always go to Files (Cove).
set -e
cd "$(dirname "$(readlink -f "$0")")"
BIN="$HOME/.local/bin"; DATA="${XDG_DATA_HOME:-$HOME/.local/share}"; ICONS="$DATA/icons/hicolor/scalable/apps"; APPS="$DATA/applications"
for t in cmake ninja; do command -v $t >/dev/null || { echo "Please install $t first (Arch: sudo pacman -S cmake ninja qt6-declarative qt6-webengine qt6-multimedia syntax-highlighting)"; exit 1; }; done
BUILD=${BUILD:-build-release}
cmake -S . -B "$BUILD" -G Ninja -DCMAKE_BUILD_TYPE=Release -DAPPS="cove;ripple;suite;keys" >/dev/null
ninja -C "$BUILD"
mkdir -p "$BIN" "$ICONS" "$APPS"
for a in cove ripple suite keys; do install -m755 -T "$BUILD/$a/rice-$a" "$BIN/.rice-$a.new"; mv -f "$BIN/.rice-$a.new" "$BIN/rice-$a"; done
install -m644 icons/*.svg "$ICONS/"
# A newly installed app can become the default for a file type nobody chose an app for; note what opens what now.
types=$(sed -n 's/^MimeType=//p' desktop/*.desktop | tr ';' '\n' | sort -u | grep / || true)
declare -A was
for t in $types; do was[$t]=$(xdg-mime query default "$t" 2>/dev/null || true); done
for f in desktop/*.desktop; do sed "s#@BIN@#$BIN#g" "$f" > "$APPS/$(basename "$f")"; done
# Open and Save panels of other apps (apps/cove/portal.h) and "Show in folder"; read by the desktop portal at the next login
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/portals.conf"
install -Dm644 portal/rice.portal "$DATA/xdg-desktop-portal/portals/rice.portal"
mkdir -p "$DATA/dbus-1/services" "$(dirname "$CONF")"
for f in portal/*.service; do sed "s#@BIN@#$BIN#g" "$f" > "$DATA/dbus-1/services/$(basename "$f")"; done
[ -f "$CONF" ] || printf '[preferred]\ndefault=hyprland;gtk\n' > "$CONF"
grep -q 'portal.FileChooser=' "$CONF" || { cp "$CONF" "$CONF.before-files"; sed -i '/^\[preferred\]/a org.freedesktop.impl.portal.FileChooser=rice;gtk' "$CONF"; }
update-desktop-database -q "$APPS" 2>/dev/null || true
if [ "$1" = --defaults ]; then
    for f in desktop/*.desktop; do
        [ "$f" = desktop/rice.ripple.desktop ] || for t in $(sed -n 's/^MimeType=//p' "$f" | tr ';' ' '); do xdg-mime default "$(basename "$f")" "$t"; done
    done
else
    for t in $types; do [ -z "${was[$t]}" ] || [ "$(xdg-mime query default "$t")" = "${was[$t]}" ] || xdg-mime default "${was[$t]}" "$t"; done
fi
for t in inode/directory x-scheme-handler/trash; do xdg-mime default rice.cove.desktop "$t"; done
gtk-update-icon-cache -qtf "$DATA/icons/hicolor" 2>/dev/null || true
echo "Installed: $(ls desktop | sed 's/^rice\.//; s/\.desktop$//' | tr '\n' ' ')"
