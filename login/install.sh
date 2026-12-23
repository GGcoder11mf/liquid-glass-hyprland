#!/bin/sh
# sudo sh install.sh          put the login screen in place and make it the default; the desktop loads behind it
# sudo sh install.sh --plain  the login screen only: the desktop starts after the password (a few black seconds)
# sudo sh install.sh --undo   back to the login screen that was there before
set -e
[ "$(id -u)" = 0 ] || { echo "Run it with sudo: sudo sh $0"; exit 1; }
T=/usr/share/sddm/themes/liquid-glass; C=/etc/sddm.conf.d/zz-liquid-glass.conf; D=/var/lib/liquid-glass-login
X=/usr/local/lib/liquid-glass; WS=/usr/share/wayland-sessions/liquid-glass.desktop
if [ "$1" = --undo ]; then rm -f "$C" "$WS"; echo "The previous login screen is back."; exit 0; fi
U=${SUDO_USER:-$([ -n "$PKEXEC_UID" ] && id -nu "$PKEXEC_UID")}; [ -n "$U" ] || { echo "Run it with sudo from your own account"; exit 1; }
H=$(getent passwd "$U" | cut -d: -f6)
command -v sddm-greeter-qt6 >/dev/null || { echo "This needs SDDM with Qt 6."; exit 1; }
L=$(dirname "$(readlink -f "$0")")
W=$(runuser -u "$U" -- mktemp -d)
runuser -u "$U" -- env HOME="$H" sh "$L/build.sh" "$W/theme"
[ -s "$W/theme/ui/Login.qml" ] && [ -s "$W/theme/ui/widgets/DepthClock.qml" ]
rm -rf "$T"; cp -r --no-preserve=ownership "$W/theme" "$T"; chown -R root:root "$T"; chmod -R a+rX,go-w "$T"; rm -rf "$W"
# The one place your account may write: the wallpaper, picture and clock settings the login screen shows.
install -d -o "$U" -g "$(id -gn "$U")" -m 755 "$D"
mkdir -p /etc/sddm.conf.d; printf '[Theme]\nCurrent=liquid-glass\n' > "$C.new"
if [ "$1" != --plain ]; then
    command -v hyprlock >/dev/null || { echo "This needs hyprlock (the backup lock screen)."; exit 1; }
    install -d -m 755 "$X"; install -m 755 "$L/session" "$L/locker" "$X/"
    install -m 644 "$L/pam" /etc/pam.d/liquid-glass
    install -m 644 "$L/liquid-glass.desktop" "$WS"
    # Opened without a password, but locked before anything is drawn (see login/session)
    printf '\n[Autologin]\nUser=%s\nSession=liquid-glass\nRelogin=false\n' "$U" >> "$C.new"
else rm -f "$WS"; fi
mv "$C.new" "$C"
echo "Done. You will see it the next time you log out or start the computer."
echo "To go back: sudo sh $L/install.sh --undo"
