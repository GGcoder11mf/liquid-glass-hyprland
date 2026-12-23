#!/bin/bash
# The part of a system update that runs as root (started by update.py through pkexec, so the password is asked once).
# Garuda's own updater does the update: mirrors, keys, a snapshot before and after, known fixes. Then what this desktop
# built for exact versions is built again, as the user, so that the glass is there after the restart.
U=$(id -nu "$PKEXEC_UID") || exit 1
H=$(getent passwd "$U" | cut -d: -f6); R="$H/.config/hypr/rices/macos"
export LANG=C LC_ALL=C TERM=xterm
qt() { pacman -Q qt6-base qt6-declarative 2>/dev/null; }
half=$(( $(nproc) / 2 )); [ $half -lt 1 ] && half=1
as_user() { runuser -u "$U" -- env HOME="$H" USER="$U" LANG=C.UTF-8 PATH=/usr/local/bin:/usr/bin taskset -c 0-$((half - 1)) nice -n 19 "$@"; }
before=$(qt)
echo "@@stage system"
if command -v garuda-update >/dev/null; then garuda-update --noconfirm; else pacman -Syu --noconfirm; fi || exit $?
echo "@@stage glass"
as_user bash "$R/scripts/plugins.sh" check || echo "@@warn The glass could not be rebuilt. It will be tried again at the next login."
if [ "$(qt)" != "$before" ]; then
    echo "@@stage apps"
    as_user bash "$R/apps/install.sh" || echo "@@warn The apps could not be rebuilt; the old ones stay."
    # the shell's engine, the same version as now (a newer one might not fit this desktop)
    C="$H/.cache/paru/clone/quickshell-git"; v=$(pacman -Q quickshell-git 2>/dev/null | grep -oE '\.g[0-9a-f]{7,}' | cut -c3-)
    if [ -n "$v" ] && [ -f "$C/PKGBUILD" ]; then
        echo "@@stage shell"
        W=$(runuser -u "$U" -- mktemp -d)
        ( cd "$W" && as_user cp -r "$C/." . && as_user rm -rf src pkg && as_user sed -i "s|git+\$url.git|git+\$url.git#commit=$v|" PKGBUILD && grep -q "#commit=$v" PKGBUILD &&
          need=$(as_user makepkg --printsrcinfo | sed -n 's/^\s*makedepends = \([^<>=]*\).*/\1/p') && pacman -S --needed --asdeps --noconfirm $need &&
          as_user env PKGDEST="$W/out" sh -c 'mkdir -p out && makepkg -f --noconfirm --skippgpcheck' && pacman -U --noconfirm "$W"/out/quickshell-git-[0-9]*.pkg.tar.* ) ||
            echo "@@warn The shell’s engine could not be rebuilt; the old one stays."
        rm -rf "$W"
    fi
fi
echo "@@stage done"
