# Arch part of init.sh (sourced by ~/.dotfiles/init.sh).

[[ "${BASH_SOURCE[0]}" != "$0" ]] || { echo "Run ~/.dotfiles/init.sh instead" >&2; exit 1; }

os_packages() {
    info "Installing packages (pacman)"
    local wanted=() available=() missing=() p
    mapfile -t wanted < <(read_list "$DOTFILES/arch/packages.txt")
    for p in "${wanted[@]}"; do
        if pacman -Si "$p" &>/dev/null || pacman -Qi "$p" &>/dev/null; then
            available+=("$p")
        else
            missing+=("$p")
        fi
    done
    if ((${#available[@]})); then
        sudo pacman -Syu --needed --noconfirm "${available[@]}"
    fi
    if ((${#missing[@]})); then
        warn "Not in the official repos (maybe they belong in arch/aur-packages.txt): ${missing[*]}"
    fi

    info "Installing AUR packages (paru)"
    if ! command -v paru &>/dev/null; then
        local tmp; tmp="$(mktemp -d)"
        git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin" &&
            (cd "$tmp/paru-bin" && makepkg -si --noconfirm) ||
            warn "Could not install paru"
        rm -rf "$tmp"
    fi
    local aur=() aur_missing=()
    mapfile -t aur < <(read_list "$DOTFILES/arch/aur-packages.txt")
    for p in "${aur[@]}"; do
        pacman -Qi "$p" &>/dev/null || aur_missing+=("$p")
    done
    if ! command -v paru &>/dev/null; then
        warn "No paru, skipping AUR packages: ${aur[*]}"
    elif ((${#aur_missing[@]})); then
        # no --noconfirm: read the PKGBUILD before confirming
        paru -S --needed "${aur_missing[@]}" || warn "AUR packages not installed: ${aur_missing[*]}"
    else
        echo "   all installed (updates: paru)"
    fi
}

os_setup() {
    info "Enabling services"
    sudo systemctl enable --now NetworkManager.service || true
    sudo systemctl enable --now bluetooth.service || true
    systemctl --user enable --now ssh-agent.socket || true
    sudo systemctl enable --now paccache.timer || true
    sudo systemctl enable --now reflector.timer || true

    info "Swap (zram)"
    if [[ ! -f /etc/systemd/zram-generator.conf ]]; then
        printf '[zram0]\n' | sudo tee /etc/systemd/zram-generator.conf >/dev/null
        sudo systemctl daemon-reload
        sudo systemctl start systemd-zram-setup@zram0.service || true
    else
        echo "   already configured"
    fi

    info "Home folders"
    xdg-user-dirs-update || true

    info "Login shell"
    if [[ "$(getent passwd "$USER" | cut -d: -f7)" != */zsh ]]; then
        chsh -s /usr/bin/zsh || warn "Shell not changed, later: chsh -s /usr/bin/zsh"
    else
        echo "   already zsh"
    fi

    info "Fonts and GTK settings"
    fc-cache -f >/dev/null
    if command -v gsettings &>/dev/null; then
        gsettings set org.gnome.desktop.interface font-name           'JetBrainsMono Nerd Font 11' || true
        gsettings set org.gnome.desktop.interface document-font-name  'JetBrainsMono Nerd Font 11' || true
        gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 11' || true
    fi

    info "Default browser"
    if [[ -f /usr/share/applications/brave-browser.desktop ]]; then
        xdg-settings set default-web-browser brave-browser.desktop || true
    else
        warn "Brave not installed, default browser unchanged"
    fi
}
