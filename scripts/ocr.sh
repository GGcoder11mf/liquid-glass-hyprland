#!/usr/bin/env bash
# Copy the text in a part of the screen (⇧⌘O): select an area, the words in it land on the clipboard.
g=$(slurp -d -b '#00000040' -c '#ffffffcc' -w 1) || exit 0
langs=$(tesseract --list-langs 2>/dev/null | tail -n +2 | grep -vE '^(osd|equ)$' | head -4 | paste -sd+)
t=$(grim -s 2 -g "$g" - | tesseract - - -l "${langs:-eng}" 2>/dev/null | sed -e 's/[[:space:]]*$//' | sed -e '/./,$!d')
S="${RICE_ROOT:-$HOME/.config/hypr/rices/macos}/shell"
say() { qs -p "$S" ipc call shell event "$@" >/dev/null 2>&1; }
if [ -n "$t" ]; then printf '%s' "$t" | wl-copy && say text_fields "Text copied" "$(printf '%s' "$t" | wc -w) words"
else say text_fields "No text found" ""; fi
