#!/usr/bin/env bash
# Sets up Arch Linux or macOS. Safe to run again.
#   ~/.dotfiles/init.sh         packages, links, settings
#   ~/.dotfiles/init.sh link    links only
# Must work with Bash 3.2, see lib.sh.

set -euo pipefail
shopt -s dotglob nullglob

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
. "$DOTFILES/lib.sh"

OS=""
case "$(uname -s)" in
    Darwin) OS=macos ;;
    Linux)  [[ -f /etc/arch-release ]] && OS=arch ;;
esac
[[ -n "$OS" ]] || die "Unsupported system, only Arch Linux and macOS"
. "$DOTFILES/$OS/init.sh"   # os_packages, os_setup

link_all() {
    info "Linking configs (common + $OS)"
    check_layers
    link_layer common
    link_layer "$OS"
    # only the config, ~/.ssh with the keys stays local
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    link "$DOTFILES/common/ssh/config" "$HOME/.ssh/config"
    # flag for the i-have-adhd plugin: load its rules in every session
    link "$DOTFILES/common/claude/.i-have-adhd-always" "$HOME/.claude/.i-have-adhd-always"
    local f
    for f in "$DOTFILES/common/vscode"/*.json; do link "$f" "$(vscode_dir)/${f##*/}"; done
    prune_links
}

case "${1:-}" in
    "")   ;;
    link) link_all; exit 0 ;;
    *)    die "Usage: ${0##*/} [link]" ;;
esac

os_packages
link_all
os_setup

info "SSH signing key"
# for "git log --show-signature"
if [[ -f "$HOME/.ssh/id_ed25519.pub" ]]; then
    echo "$(git config --file "$DOTFILES/common/.config/git/config" user.email) namespaces=\"git\" $(cut -d' ' -f1,2 "$HOME/.ssh/id_ed25519.pub")" \
        > "$HOME/.ssh/allowed_signers"
    echo "   updated ~/.ssh/allowed_signers"
else
    warn "No SSH key: commits are signed, create one first (ssh-keygen -t ed25519)"
fi

info "Theme"
"$DOTFILES/common/bin/theme.sh" apply

info "tmux plugins"
if [[ ! -d "$HOME/.tmux/plugins/tpm" ]]; then
    git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm" || warn "Could not clone TPM"
else
    echo "   TPM already installed"
fi

info "Claude Code plugins"
if command -v claude >/dev/null 2>&1; then
    installed="$(claude plugin list 2>/dev/null || true)"
    for repo in ayghri/i-have-adhd DietrichGebert/ponytail; do
        name="${repo#*/}"
        if grep -q "$name@$name" <<<"$installed"; then
            echo "   $name already installed"
        else
            { claude plugin marketplace add "$repo" \
                && claude plugin install "$name@$name"; } || warn "Could not install $name"
        fi
    done
fi

info "GitHub login"
if command -v gh >/dev/null 2>&1; then
    if gh auth status >/dev/null 2>&1; then
        echo "   already logged in"
    else
        gh auth login --hostname github.com --git-protocol https --web || warn "Skipped GitHub login, later: gh auth login"
    fi
fi

info "Done. Log out and back in once."
