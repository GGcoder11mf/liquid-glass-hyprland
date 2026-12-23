#!/usr/bin/env bash
# Open the file manager: Cove (this rice's own), or Dolphin / the default one if Cove isn't built.
#   files.sh [FOLDER | trash: | computer:]
p="${1:-}"
c=$(command -v rice-cove || true); [ -z "$c" ] && [ -x "$HOME/.local/bin/rice-cove" ] && c="$HOME/.local/bin/rice-cove"
if [ -n "$c" ]; then
    case "$p" in trash:*) p="trash:" ;; computer:*) p="/" ;; esac
    exec "$c" ${p:+"$p"}
elif command -v dolphin >/dev/null; then exec dolphin --new-window ${p:+"$p"}
else exec xdg-open "${p:-$HOME}"; fi
