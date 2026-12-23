#!/bin/sh
# sudo sh install.sh          put the login screen in place and make it the default
# sudo sh install.sh --undo   back to the login screen that was there before
set -e
[ "$(id -u)" = 0 ] || { echo "Run it with sudo: sudo sh $0"; exit 1; }
T=/usr/share/sddm/themes/liquid-glass; C=/etc/sddm.conf.d/zz-liquid-glass.conf; D=/var/lib/liquid-glass-login
if [ "$1" = --undo ]; then rm -f "$C"; echo "The previous login screen is back."; exit 0; fi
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
mkdir -p /etc/sddm.conf.d; printf '[Theme]\nCurrent=liquid-glass\n' > "$C"
echo "Done. You will see it the next time you log out or start the computer."
echo "To go back: sudo sh $L/install.sh --undo"
