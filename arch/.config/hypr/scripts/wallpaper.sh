#!/usr/bin/env bash
# Wallpaper in theme colors (called by theme.sh).
#
#   wallpaper.sh dark|light    build if needed, then show
#   wallpaper.sh build         rebuild both
#
# Source: ../wallpaper/background.webp, grayscale, brightness stretched to 0..1.
# Any other image works too, it gets the same treatment. To replace it:
#   magick image.png -alpha off -colorspace Gray -auto-level -quality 95 background.webp
#
# A gradient map recolors it by brightness to the palette (dark → background,
# bright → accents) and Lanczos scales it to the exact screen size, so swaybg
# shows it 1:1 without its own blurry scaling.
# Output: ~/.local/share/wallpaper/<dark|light>-<WxH>.png

set -uo pipefail

SRC="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)/wallpaper/background.webp"
OUT="${XDG_DATA_HOME:-$HOME/.local/share}/wallpaper"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/theme"

# "<brightness 0..1> <color>", dark to bright. Measured on the current image:
# deepest ~0.01, dark band ~0.06, sky/left wave ~0.14-0.24, right waves ~0.38-0.55, logo ~0.90
STOPS_dark=(
    "0.00 #0c0c11"
    "0.06 #16161e"
    "0.17 #1a1b26"
    "0.24 #24283b"
    "0.38 #2f3d6e"
    "0.56 #3d59a1"
    "0.76 #7aa2f7"
    "0.95 #7dcfff"
    "1.00 #c0caf5"
)
STOPS_light=(
    "0.00 #eeeef2"
    "0.06 #e1e2e7"
    "0.17 #d6d9e6"
    "0.24 #c8cee3"
    "0.38 #a9b8e3"
    "0.56 #7f9de0"
    "0.76 #2e7de9"
    "0.95 #145aba"
    "1.00 #1f366c"
)

# largest physical monitor resolution, e.g. "3000x2000" (empty = original size)
screen_size() {
    command -v hyprctl &>/dev/null || return 0
    hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
ms = json.load(sys.stdin)
if ms:
    m = max(ms, key=lambda m: m["width"] * m["height"])
    w, h = (m["height"], m["width"]) if m.get("transform", 0) % 2 else (m["width"], m["height"])
    print(f"{w}x{h}")' 2>/dev/null
}

make_clut() {
    local -n stops="STOPS_$1"
    local args=() i p1 c1 p2 c2 n
    for ((i = 0; i < ${#stops[@]} - 1; i++)); do
        read -r p1 c1 <<<"${stops[i]}"
        read -r p2 c2 <<<"${stops[i+1]}"
        n=$(awk -v a="$p1" -v b="$p2" 'BEGIN { n = int((b - a) * 256 + 0.5); print (n < 1 ? 1 : n) }')
        args+=( "(" -size "1x$n" "gradient:$c1-$c2" ")" )
    done
    magick "${args[@]}" -append -resize '1x256!' "$2"
}

build() {
    local m="$1" size="${2:-$(screen_size)}" clut img fit=()
    [[ -f "$SRC" ]] || return 1
    img="$OUT/$m${size:+-$size}.png"
    # fill the screen like swaybg -m fill, crop centered
    [[ -n "$size" ]] && fit=(-filter Lanczos -resize "${size}^" -gravity center -extent "$size")
    command -v magick &>/dev/null || { echo "imagemagick missing" >&2; return 1; }
    mkdir -p "$OUT"
    clut=$(mktemp --suffix=.png)
    make_clut "$m" "$clut"
    magick "$SRC" -alpha off "${fit[@]}" -colorspace Gray -auto-level "$clut" -clut -colorspace sRGB "$img.tmp.png" \
        && mv "$img.tmp.png" "$img"
    rm -f "$clut"
}

show() {
    local m="$1" size img old
    [[ -f "$SRC" ]] || return 0
    size=$(screen_size)
    img="$OUT/$m${size:+-$size}.png"
    if [[ ! -f "$img" || "$SRC" -nt "$img" || "$0" -nt "$img" ]]; then
        build "$m" "$size" || return 1
    fi
    command -v swaybg &>/dev/null || return 0
    [[ -n "${WAYLAND_DISPLAY:-}" ]] || return 0
    old=$(pgrep -x swaybg)
    setsid -f swaybg -i "$img" -m fill >/dev/null 2>&1 </dev/null   # fill only matters for other monitors
    # new one first, then kill the old one: no flicker
    sleep 0.5
    [[ -n "$old" ]] && kill $old 2>/dev/null
    return 0
}

case "${1:-}" in
    dark|light) show "$1" ;;
    build)      build dark && build light ;;
    *) echo "Usage: ${0##*/} dark|light|build" >&2; exit 1 ;;
esac
