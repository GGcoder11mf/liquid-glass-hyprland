#!/bin/sh
# Start the shell (menu bar, Dock, panels, lock screen). The allocator hands memory it no longer needs back to the
# system by itself; nothing is unloaded, so everything opens as fast as before.
export MALLOC_CONF="narenas:2,background_thread:true,dirty_decay_ms:10000,muzzy_decay_ms:0"
exec qs -p "$(dirname "$(readlink -f "$0")")/../shell" -d >/dev/null 2>&1
