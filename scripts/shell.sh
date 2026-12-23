#!/bin/sh
# Start the shell (menu bar, Dock, panels, lock screen). The allocator hands memory it no longer needs back to the
# system by itself; nothing is unloaded, so everything opens as fast as before.
export MALLOC_CONF="narenas:2,background_thread:true,dirty_decay_ms:10000,muzzy_decay_ms:0"
# Under its own name: ananicy has a rule for another shell called "qs" that puts it behind everything else, and then
# Spotlight and the Dock stutter as soon as something is busy. A little ahead of ordinary programs instead.
bin="$HOME/.local/share/macos-rice/bin/rice-shell"
[ -x "$bin" ] || { mkdir -p "${bin%/*}" && ln -sf "$(command -v qs)" "$bin"; }
[ -x "$bin" ] || bin=qs
renice -n -4 -p $$ >/dev/null 2>&1
exec "$bin" -p "$HOME/.config/hypr/rices/macos/shell" -d >/dev/null 2>&1
