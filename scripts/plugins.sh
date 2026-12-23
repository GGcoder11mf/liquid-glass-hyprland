#!/usr/bin/env bash
# Build the rice's Hyprland plugins against the installed Hyprland.
#   plugins.sh check    rebuild only if Hyprland was updated since the last build
#   plugins.sh build    always rebuild
# liquidglass: from plugins/liquidglass (this rice).  hyprbars: from ~/.local/src/hyprland-plugins.
R="${RICE_ROOT:-$HOME/.config/hypr/rices/macos}"
P="$R/plugins"
# the installed version, which is what a build is made for: right after a system update the running one is still the old
H=/usr/include/hyprland/src/version.h
ver=$(sed -n 's/^#define GIT_COMMIT_HASH *"\(.*\)"/\1/p' $H 2>/dev/null)
stamp="$P/.built-for"
[ "$1" = check ] && [ -n "$ver" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$ver" ] && exit 0

ok=1
make -C "$P/liquidglass" -B >/dev/null 2>&1 || { echo "liquidglass: build failed" >&2; ok=0; }
src="$HOME/.local/src/hyprland-plugins"
if [ -d "$src/hyprbars" ]; then
    tag=$(sed -n 's/^#define GIT_TAG *"\(.*\)"/\1/p' $H 2>/dev/null)
    # hyprpm.toml pins a plugin commit per Hyprland commit (or release tag, in the trailing comment)
    (cd "$src" && git fetch -q 2>/dev/null && git checkout -q origin/HEAD -- hyprpm.toml 2>/dev/null
     pin=$( { grep "\"$ver\"" hyprpm.toml; grep -E "# ${tag#v}\s*$" hyprpm.toml; } 2>/dev/null | head -1 | grep -oE '[0-9a-f]{40}' | tail -1)
     [ -n "$pin" ] && git checkout -q "$pin")
    # our window buttons (exact symbols, glass, spring) on top of the official plugin
    (cd "$src" && git checkout -q -- hyprbars && git clean -fdq hyprbars && git apply "$P/hyprbars.patch") || echo "hyprbars: patch did not apply, building it plain" >&2
    make -C "$src/hyprbars" -B >/dev/null 2>&1 && cp "$src/hyprbars/hyprbars.so" "$P/hyprbars.so.new" && mv "$P/hyprbars.so.new" "$P/hyprbars.so" || { echo "hyprbars: build failed" >&2; ok=0; }
fi
[ $ok = 1 ] && [ -n "$ver" ] && echo "$ver" > "$stamp"
[ $ok = 1 ]
