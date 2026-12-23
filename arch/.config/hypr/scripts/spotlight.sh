#!/usr/bin/env bash
# Spotlight-style launcher (Super + Space).
# One search for everything:
#   App        -> Enter starts the app
#   System     -> shut down, restart, suspend, log out, reload, ...
#   WiFi       -> on/off, connect/disconnect networks, settings
#   Bluetooth  -> on/off, connect/disconnect paired devices, settings
#   Audio      -> volume, mute, mixer
#   Display    -> brightness
#   Battery    -> current charge (info only)
#   SSH        -> copy public key, unlock (ssh-add), create key
#   Theme      -> dark, light or system (by time of day), see theme.sh
#   Key        -> Enter runs the keybind's action (from ../keybinds.txt)
#   Folder     -> Enter opens a terminal in that folder
# Typing "?" first shows only keybinds.
#
# Without arguments: opens a floating Kitty window with the picker, waits
# until it is closed and then runs the selection. The action runs only after
# the window is gone, so window actions (close, float, move, ...) hit the
# window that was focused before, not the spotlight window.
#
# Actions: app <desktop file> | dir <path> | exec <shell cmd>
#          | term <shell cmd, runs in a terminal> | hold <like term, terminal stays open>
#          | lua <hl.dsp expression>

KEYBINDS="$HOME/.config/hypr/keybinds.txt"

# ---------- entries: "<label><TAB><action>" ----------

# entry <category> <text> [action]
entry() { printf '%-11s%s\t%s\n' "$1" "$2" "${3:-}"; }

list_apps() {
    local dirs=("$HOME/.local/share/applications" /usr/share/applications)
    local seen=" "
    for d in "${dirs[@]}"; do
        [[ -d "$d" ]] || continue
        for f in "$d"/*.desktop; do
            local id="${f##*/}"
            [[ "$seen" == *" $id "* ]] && continue   # user entry overrides system
            seen+="$id "
            # respect OnlyShowIn/NotShowIn: otherwise e.g. XFCE entries like
            # "Log Out" (xfce4-session-logout) show up that don't work here
            awk -v file="$f" -v desk=":${XDG_CURRENT_DESKTOP:-Hyprland}:" '
                function match_desk(list,   n, i, a) {
                    n = split(list, a, ";")
                    for (i = 1; i <= n; i++) if (a[i] != "" && index(desk, ":" a[i] ":")) return 1
                    return 0
                }
                /^\[/ { main = ($0 == "[Desktop Entry]"); next }
                !main { next }
                /^Name=/      && !name { name = substr($0, 6) }
                /^Type=/      { type = substr($0, 6) }
                /^NoDisplay=true/ { hide = 1 }
                /^Hidden=true/    { hide = 1 }
                /^OnlyShowIn=/ && !match_desk(substr($0, 12)) { hide = 1 }
                /^NotShowIn=/  &&  match_desk(substr($0, 11)) { hide = 1 }
                END {
                    if (name && type == "Application" && !hide)
                        printf "%-11s%s\tapp %s\n", "App", name, file
                }' "$f"
        done
    done | sort -t$'\t' -k1,1 -f
}

list_system() {
    entry System "Shut down"        "exec systemctl poweroff"
    entry System "Restart"          "exec systemctl reboot"
    entry System "Suspend"          "exec systemctl suspend"
    entry System "Log out"          "exec command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"
    entry System "Reload Hyprland"  "exec hyprctl reload"
    entry System "Restart Waybar"   "exec pkill waybar; sleep 0.3; setsid -f waybar >/dev/null 2>&1"
    command -v syncthing &>/dev/null && entry System "Syncthing" "exec xdg-open http://127.0.0.1:8384"
    entry System "Update system" "hold if command -v paru &>/dev/null; then paru -Syu; elif command -v yay &>/dev/null; then yay -Syu; else sudo pacman -Syu; fi"
    [[ -x "$HOME/.dotfiles/init.sh" ]] && entry System "Run dotfiles init (install + link)" "hold ~/.dotfiles/init.sh"
}

list_wifi() {
    command -v nmcli &>/dev/null || return
    if [[ "$(nmcli radio wifi 2>/dev/null)" == enabled ]]; then
        entry WiFi "Turn off"  "exec nmcli radio wifi off"
        # IN-USE:SSID:SIGNAL from the cached scan (fast, no rescan)
        timeout 2 nmcli -t -f IN-USE,SSID,SIGNAL dev wifi list --rescan no 2>/dev/null |
            sed 's/\\:/\x01/g' | sort -t: -k3,3nr | awk -F: '!seen[$2]++ && $2 != ""' |
            while IFS=: read -r inuse ssid signal; do
                ssid="${ssid//$'\x01'/:}"
                if [[ "$inuse" == "*" ]]; then
                    entry WiFi "Disconnect: $ssid" "exec nmcli connection down id $(printf %q "$ssid")"
                else
                    entry WiFi "Connect: $ssid ($signal%)" "term nmcli --ask dev wifi connect $(printf %q "$ssid")"
                fi
            done
    else
        entry WiFi "Turn on" "exec nmcli radio wifi on"
    fi
    [[ "$(nmcli radio wifi 2>/dev/null)" == enabled ]] && entry WiFi "Scan for networks (reopen Spotlight after)" "exec nmcli dev wifi rescan"
    entry WiFi "Network settings" "exec nm-connection-editor"
}

list_bluetooth() {
    command -v bluetoothctl &>/dev/null || return
    if timeout 1 bluetoothctl show 2>/dev/null | grep -q "Powered: yes"; then
        entry Bluetooth "Turn off" "exec bluetoothctl power off"
        timeout 1 bluetoothctl devices Paired 2>/dev/null |
            while read -r _ mac name; do
                if timeout 1 bluetoothctl info "$mac" 2>/dev/null | grep -q "Connected: yes"; then
                    entry Bluetooth "Disconnect: $name" "exec bluetoothctl disconnect $mac"
                else
                    entry Bluetooth "Connect: $name" "exec bluetoothctl connect $mac"
                fi
            done
    else
        entry Bluetooth "Turn on" "exec sh -c 'rfkill unblock bluetooth; sleep 1; bluetoothctl power on'"
    fi
    entry Bluetooth "Bluetooth settings" "exec blueman-manager"
}

list_audio() {
    local vol
    vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{printf "%d%%%s", $2*100, ($3 ? " muted" : "")}')
    entry Audio "Volume up${vol:+ (now $vol)}" "exec wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 10%+"
    entry Audio "Volume down"                  "exec wpctl set-volume @DEFAULT_AUDIO_SINK@ 10%-"
    entry Audio "Mute / unmute"                "exec wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
    entry Audio "Mute / unmute microphone"     "exec wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"
    entry Audio "Audio mixer"                  "exec pavucontrol"
}

list_display() {
    command -v brightnessctl &>/dev/null || return
    local b
    b=$(brightnessctl -m 2>/dev/null | cut -d, -f4)
    entry Display "Brightness up${b:+ (now $b)}" "exec brightnessctl set 10%+"
    entry Display "Brightness down"              "exec brightnessctl set 10%-"
}

list_ssh() {
    local key="$HOME/.ssh/id_ed25519"
    if [[ -f "$key.pub" ]]; then
        entry SSH "Copy public key to clipboard" "exec wl-copy < $key.pub && notify-send -t 2000 'SSH' 'Public key copied'"
        entry SSH "Unlock key (ssh-add)"        "term ssh-add $key"
    else
        entry SSH "Create key (ed25519)" "term ssh-keygen -t ed25519 -f $key -C \"$(git config user.email 2>/dev/null)\""
    fi
}

list_theme() {
    local t="$HOME/.local/bin/theme.sh" cur
    [[ -x "$t" ]] || return
    cur=$("$t" mode)
    local m label
    for m in dark light system; do
        case $m in
            dark)   label="Dark" ;;
            light)  label="Light" ;;
            system) label="System (light by day, dark at night)" ;;
        esac
        [[ "$m" == "$cur" ]] && label+="  (current)"
        entry Theme "$label" "exec $t $m"
    done
}

list_battery() {
    local bat
    for bat in /sys/class/power_supply/BAT*; do
        [[ -r "$bat/capacity" ]] || continue
        entry Battery "$(<"$bat/capacity")% ($(<"$bat/status"))"
    done
}

list_keybinds() {
    [[ -f "$KEYBINDS" ]] || return
    sed 's/^/Key        /' "$KEYBINDS"
}

list_folder_paths() {
    local excludes=(node_modules .git .cache target build dist __pycache__)
    if command -v fd &>/dev/null; then
        local ex=()
        for e in "${excludes[@]}"; do ex+=(--exclude "$e"); done
        fd --type d --max-depth 5 "${ex[@]}" . "$HOME" 2>/dev/null
    else
        local ex=()
        for e in "${excludes[@]}"; do ex+=(-name "$e" -o); done
        find "$HOME" -mindepth 1 -maxdepth 5 \( "${ex[@]}" -name '.*' \) -prune \
             -o -type d -print 2>/dev/null
    fi
    # hidden, but often needed
    [[ -d "$HOME/.config" ]] && { echo "$HOME/.config"; find -L "$HOME/.config" -mindepth 1 -maxdepth 1 -type d 2>/dev/null; }
    [[ -d "$HOME/.dotfiles" ]] && { echo "$HOME/.dotfiles"; find "$HOME/.dotfiles" -mindepth 1 -maxdepth 4 -name .git -prune -o -type d -print 2>/dev/null; }
}

list_folders() {
    entry Folder "~" "dir $HOME"
    list_folder_paths | sed 's:/$::' | sort -u | while IFS= read -r p; do
        entry Folder "~${p#"$HOME"}" "dir $p"
    done
}

list_all() {
    list_apps
    list_system
    list_wifi
    list_bluetooth
    list_audio
    list_display
    list_battery
    list_ssh
    list_theme
    list_keybinds
    list_folders
}

# ---------- picker (runs inside the Kitty window) ----------

# Tokyonight Night / Day, depending on theme.sh
fzf_colors() {
    if [[ "$("$HOME/.local/bin/theme.sh" get 2>/dev/null)" == light ]]; then
        echo "fg:#3d4a7a,fg+:#1f366c,bg:#e1e2e7,bg+:#c4c8da,hl:#145aba,hl+:#006485,prompt:#7920ed,query:#1f366c,pointer:#145aba,gutter:#e1e2e7,separator:#6b73a4"
    else
        echo "fg:#a9b1d6,fg+:#c0caf5,bg:#1a1b26,bg+:#292e42,hl:#7aa2f7,hl+:#7dcfff,prompt:#bb9af7,query:#c0caf5,pointer:#7aa2f7,gutter:#1a1b26,separator:#414868"
    fi
}

pick() {
    local out="$1"
    if ! command -v fzf &>/dev/null; then
        echo "fzf is not installed, search unavailable."
        read -rsn1 -p $'\nPress any key to close …'
        return
    fi
    local all keys
    all=$(mktemp) keys=$(mktemp)
    trap 'rm -f "$all" "$keys"' EXIT
    list_all > "$all"
    list_keybinds > "$keys"

    # "?" on an empty search -> only keybinds, Backspace on empty -> everything
    fzf --prompt="Search: " \
            --bind "?:transform:[[ -z {q} && \$FZF_PROMPT == 'Search: ' ]] && echo 'change-prompt(Search: ?)+reload(cat $keys)' || echo 'put(?)'" \
            --bind "backward-eof:change-prompt(Search: )+reload(cat $all)" \
            --delimiter=$'\t' \
            --with-nth=1 \
            --tiebreak=begin,length \
            --layout=reverse \
            --border=none \
            --padding="1,2" \
            --info=hidden \
            --pointer=" " \
            --color="$(fzf_colors)" \
            < "$all" | cut -f2- > "$out"
}

if [[ "${1:-}" == "--pick" ]]; then
    pick "$2"
    exit
fi

# ---------- launcher mode ----------

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

kitty --class hypr-spotlight -e "$0" --pick "$tmp"

action=$(<"$tmp")
[[ -z "$action" ]] && exit

sleep 0.15  # let focus return to the previous window

run() { setsid -f "$@" >/dev/null 2>&1 < /dev/null; }

case "$action" in
    app\ *)  run gio launch "${action#app }" ;;
    dir\ *)  run kitty --directory "${action#dir }" ;;
    exec\ *) run bash -c "${action#exec }" ;;
    term\ *) run kitty bash -c "${action#term }; echo; read -rsn1 -p 'Press any key to close …'" ;;
    # hold: show the result, discard leftover keypresses, then keep a shell open (close: exit / Super + C)
    hold\ *) run kitty bash -c "${action#hold }
              rc=\$?; echo
              if ((rc == 0)); then printf '\\033[1;32m==> Done\\033[0m\\n'; else printf '\\033[1;31m==> Failed (exit %s)\\033[0m\\n' \$rc; fi
              while read -rt 0.1 -n 1000 _; do :; done
              echo 'Window stays open, close with: exit or Super + C'
              exec bash" ;;
    lua\ *)  hyprctl dispatch "${action#lua }" >/dev/null ;;
esac
