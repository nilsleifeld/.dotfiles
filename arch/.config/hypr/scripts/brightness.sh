#!/usr/bin/env bash
# Laptop screen brightness: brightness.sh up|down
# The panel still glows at its lowest level, so one step further switches it off.

min=2
screen=eDP-1

is_on() { grep -qx On /sys/class/drm/card*-"$screen"/dpms; }
power() { hyprctl dispatch "hl.dsp.dpms({ action = \"$1\", monitor = \"$screen\" })" >/dev/null; }

case "$1" in
    up)
        is_on || power enable
        brightnessctl -q -e4 -n"$min" set 5%+ ;;
    down)
        if (( $(brightnessctl get) > min )); then
            brightnessctl -q -e4 -n"$min" set 5%-
        elif is_on; then
            power disable
        fi ;;
    *) echo "usage: ${0##*/} up|down" >&2; exit 1 ;;
esac
