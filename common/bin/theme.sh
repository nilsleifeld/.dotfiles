#!/usr/bin/env bash
# Light/dark for everything (Tokyonight Day / Night), Arch and macOS.
#
#   theme.sh dark | light | system   set mode and apply
#   theme.sh apply                   (re)apply the current mode
#   theme.sh get | mode              effective mode (dark/light) | chosen mode
#   theme.sh daemon                  in "system" mode, switch at sunrise/sunset
#   theme.sh sun                     today's sunrise/sunset
#   theme.sh next | prev | waybar    for the Waybar module
#
# State in ~/.local/state/theme/{mode,current}. Each program has a -dark and a
# -light file; this only points a git-ignored symlink at one and reloads it.
# Must work with Bash 3.2 and BSD date (macOS).

set -uo pipefail

# sunrise/sunset location: center of Germany (off by at most ~20 min within Germany)
LAT=51.2
LON=10.4

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/theme"
CFG="$HOME/.config"
mkdir -p "$STATE"

mode() { cat "$STATE/mode" 2>/dev/null || echo dark; }

# unix time as local HH:MM (GNU date: -d @…, BSD date: -r …)
hm() { date -d "@$1" +%H:%M 2>/dev/null || date -r "$1" +%H:%M; }

# today's sunrise and sunset as unix time: "<rise> <set>" (NOAA approximation, ~1-2 min)
sun_times() {
    local now day0 doy
    now=$(date +%s)
    day0=$((now - now % 86400))   # today 00:00 UTC
    doy=$(date -u +%j)
    awk -v lat="$LAT" -v lon="$LON" -v doy="$((10#$doy))" -v day0="$day0" 'BEGIN {
        pi = atan2(0, -1); r = pi / 180
        g = 2 * pi / 365 * (doy - 1)
        eq = 229.18 * (0.000075 + 0.001868*cos(g) - 0.032077*sin(g) - 0.014615*cos(2*g) - 0.040849*sin(2*g))
        d  = 0.006918 - 0.399912*cos(g) + 0.070257*sin(g) - 0.006758*cos(2*g) + 0.000907*sin(2*g) - 0.002697*cos(3*g) + 0.00148*sin(3*g)
        x  = cos(90.833*r) / (cos(lat*r) * cos(d)) - sin(lat*r)/cos(lat*r) * sin(d)/cos(d)
        if (x > 1) x = 1; if (x < -1) x = -1          # polar night / midnight sun
        ha = atan2(sqrt(1 - x*x), x) / r              # acos
        rise = 720 - 4 * (lon + ha) - eq              # minutes after 00:00 UTC
        set  = 720 - 4 * (lon - ha) - eq
        printf "%d %d\n", day0 + rise * 60, day0 + set * 60
    }'
}
by_time() {
    local rise set now
    read -r rise set < <(sun_times)
    now=$(date +%s)
    ((now >= rise && now < set)) && echo light || echo dark
}
effective() { local m; m=$(mode); [[ "$m" == system ]] && by_time || echo "$m"; }

write() { printf '%s\n' "$2" > "$1.tmp" && mv "$1.tmp" "$1"; }   # atomic, for watchers

# relative symlink <dir> <name> <target>, only if the target exists
link() { [[ -e "$1/$3" ]] && ln -sfn "$3" "$1/$2"; }

apply_linux() {
    local m="$1"
    link "$CFG/waybar" colors.css "colors-$m.css"
    if [[ -d "$CFG/dunst" ]]; then
        mkdir -p "$CFG/dunst/dunstrc.d"
        link "$CFG/dunst/dunstrc.d" theme.conf "../theme-$m.conf"
    fi

    # GTK apps and browsers
    if command -v gsettings &>/dev/null; then
        if [[ "$m" == dark ]]; then
            gsettings set org.gnome.desktop.interface color-scheme prefer-dark
            gsettings set org.gnome.desktop.interface gtk-theme Adwaita-dark
        else
            gsettings set org.gnome.desktop.interface color-scheme prefer-light
            gsettings set org.gnome.desktop.interface gtk-theme Adwaita
        fi
    fi 2>/dev/null

    # in the background, the first recolor takes ~10 s
    [[ -x "$CFG/hypr/scripts/wallpaper.sh" ]] && "$CFG/hypr/scripts/wallpaper.sh" "$m" >/dev/null 2>&1 &

    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && hyprctl reload >/dev/null 2>&1
    pkill -SIGUSR2 -x waybar 2>/dev/null   # also reloads custom/theme
    pkill -x dunst 2>/dev/null             # restarts on the next notification (D-Bus)
}

apply() {
    local m; m=$(effective)
    write "$STATE/current" "$m"

    # Neovim watches $STATE/current itself
    link "$CFG/kitty"   theme.conf "tokyonight-$m.conf"
    link "$CFG/ghostty" theme.conf "theme-$m.conf"
    link "$CFG/tmux"    theme.conf "theme-$m.conf"

    [[ "$(uname -s)" == Darwin ]] || apply_linux "$m"

    pkill -SIGUSR1 -x kitty   2>/dev/null
    pkill -SIGUSR2 -x ghostty 2>/dev/null
    command -v tmux &>/dev/null && tmux source-file "$CFG/tmux/tmux.conf" 2>/dev/null
    true
}

case "${1:-apply}" in
    dark|light|system) write "$STATE/mode" "$1"; apply ;;
    apply)  apply ;;
    get)    effective ;;
    sun)    read -r rise set < <(sun_times)
            echo "Sunrise $(hm "$rise"), sunset $(hm "$set") ($(date +%Z))" ;;
    mode)   mode ;;
    daemon)
        exec 9>"$STATE/daemon.lock"
        flock -n 9 || exit 0
        apply
        last=$(effective)
        while sleep 60 9>&-; do   # sleep without the lock, or it blocks a restart
            now=$(effective)
            [[ "$now" != "$last" ]] && { apply; last=$now; }
        done ;;
    next|prev)
        order=(dark light system); cur=$(mode); i=0
        for k in "${!order[@]}"; do [[ "${order[$k]}" == "$cur" ]] && i=$k; done
        [[ "$1" == next ]] && i=$(( (i + 1) % 3 )) || i=$(( (i + 2) % 3 ))
        write "$STATE/mode" "${order[$i]}"; apply ;;
    waybar)
        m=$(mode)
        case $m in
            dark)   icon=$'\U000F0594'; tip="Theme: Dark" ;;
            light)  icon=$'\U000F05A8'; tip="Theme: Light" ;;
            *)      read -r rise set < <(sun_times)
                    icon=$'\U000F050E'; tip="Theme: System (now $(effective))\\nLight $(hm "$rise")–$(hm "$set") (sunrise–sunset)" ;;
        esac
        printf '{"text":"%s","tooltip":"%s\\nClick: next · Right click: back","class":"%s"}\n' "$icon" "$tip" "$m" ;;
    *) echo "Usage: ${0##*/} dark|light|system|next|prev|apply|get|mode|sun|daemon|waybar" >&2; exit 1 ;;
esac
