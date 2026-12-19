# macOS part of init.sh (sourced by ~/.dotfiles/init.sh). Bash 3.2, see lib.sh.

[[ "${BASH_SOURCE[0]}" != "$0" ]] || { echo "Run ~/.dotfiles/init.sh instead" >&2; exit 1; }

# Homebrew on the PATH for this script (the shell gets it from .zprofile)
brew_env() {
    local b
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x "$b" ]]; then eval "$("$b" shellenv)"; return 0; fi
    done
    return 1
}

os_packages() {
    info "Homebrew"
    if brew_env; then
        echo "   already installed"
    else
        # also installs the Xcode Command Line Tools
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        brew_env || die "Homebrew not found, run init.sh again afterwards"
    fi

    info "Installing packages (brew bundle)"
    brew bundle --file="$DOTFILES/macos/Brewfile" || warn "Not all packages from macos/Brewfile were installed"
}

os_setup() {
    info "Login shell"
    if [[ "$(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')" != */zsh ]]; then
        chsh -s /bin/zsh || warn "Shell not changed, later: chsh -s /bin/zsh"
    else
        echo "   already zsh"
    fi

    # the theme daemon used to run here; system mode is Hyprland only
    local plist="$HOME/Library/LaunchAgents/local.dotfiles.theme.plist"
    if [[ -e "$plist" ]]; then
        launchctl bootout "gui/$(id -u)/local.dotfiles.theme" 2>/dev/null || true
        rm -f "$plist"
    fi
}
