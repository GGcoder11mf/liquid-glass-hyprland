#!/bin/sh
# vault.sh BUILDDIR: the vault against a made-up file, then against a real keyring of its own (new HOME, new D-Bus: yours is not touched)
B=$(readlink -f "$1/suite/vault-test"); T=$(mktemp -d); export QT_QPA_PLATFORM=offscreen
MACOS_TEST=1 MACOS_STATE=$T "$B" | tee $T/out; for a in sha1 sha256 sha512; do command -v oathtool >/dev/null && echo "oathtool $a $(oathtool --totp=$a -d 8 -b GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ)"; done
mkdir -p $T/home $T/run; chmod 700 $T/run
env -u MACOS_TEST -u DBUS_SESSION_BUS_ADDRESS -u WAYLAND_DISPLAY -u DISPLAY HOME=$T/home XDG_DATA_HOME=$T/home/.local/share XDG_CONFIG_HOME=$T/home/.config XDG_RUNTIME_DIR=$T/run \
  timeout 40 dbus-run-session -- sh -c 'printf pw | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1; sleep 1; busctl --user status org.freedesktop.secrets 2>/dev/null | grep -E "^(Comm|PID)="; "$0"' "$B"
rm -rf "$T"
