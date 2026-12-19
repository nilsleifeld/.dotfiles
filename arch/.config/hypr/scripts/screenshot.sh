#!/usr/bin/env bash
# Screenshot of a selected area (Super + Shift + S).
# Saves to ~/Pictures/Screenshots and copies the image to the clipboard.

dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

area=$(slurp) || exit 0   # Esc cancels
grim -g "$area" "$file" || exit 1
wl-copy --type image/png < "$file"

command -v notify-send &>/dev/null && notify-send -t 2000 "Screenshot saved" "$file"
exit 0
