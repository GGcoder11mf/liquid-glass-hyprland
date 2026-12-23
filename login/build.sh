#!/bin/sh
# build.sh OUT — makes the login screen (an SDDM theme) from the desktop's own files, so both look the same.
set -e
L=$(dirname "$(readlink -f "$0")"); S=$L/../shell; O=${1:?where to}
mkdir -p "$O/ui/services" "$O/ui/clock" "$O/ui/widgets" "$O/ui/shaders" "$O/ui/fonts"
cp "$L/Main.qml" "$L/metadata.desktop" "$L/theme.conf" "$O/"
cp "$L/ui/Login.qml" "$O/ui/"; cp "$L"/ui/services/* "$O/ui/services/"
port() { sed -e 's#^import qs\.services#import "../services"#' -e 's#^import qs\.clock#import "../clock"#' -e '/^import Quickshell/d' "$1" > "$2"; }
for f in "$S"/clock/*.qml; do port "$f" "$O/ui/clock/$(basename "$f")"; done
for f in DepthClock LensGlass Sym Txt; do port "$S/widgets/$f.qml" "$O/ui/widgets/$f.qml"; done
sed -e '/^import Quickshell/d; /^import qs/d' -e 's/^Singleton {/Item {/' -e '/^    IpcHandler {/,/^    }/d' "$S/services/Clocks.qml" > "$O/ui/services/Clocks.qml"
cp "$S/shaders/glyphglass.frag.qsb" "$S/shaders/behind.frag.qsb" "$S/shaders/lens.frag.qsb" "$O/ui/shaders/"
# whatever other shaders the faces use
for q in $(grep -hoE 'shaders/[a-z]+\.frag\.qsb' "$S"/clock/*.qml | sort -u); do cp "$S/$q" "$O/ui/shaders/"; done
# the login screen can't look into anybody's home, so it carries its fonts
for w in Thin ExtraLight Light Regular Medium SemiBold Bold ExtraBold Black; do f=$(fc-list ':family=Inter Display' file | sed 's/: *$//' | grep "InterDisplay-$w\.[ot]tf" | head -1); [ -n "$f" ] && cp "$f" "$O/ui/fonts/"; done
f=$(fc-list ':family=Inter Variable' file | sed 's/: *$//' | grep -v Italic | head -1); [ -n "$f" ] && cp "$f" "$O/ui/fonts/InterVariable.ttf"
f=$(fc-list ':family=Material Symbols Rounded' file | sed 's/: *$//' | head -1); [ -n "$f" ] && cp "$f" "$O/ui/fonts/Symbols.ttf"
ln -sfn /var/lib/liquid-glass-login/theme.conf.user "$O/theme.conf.user"
