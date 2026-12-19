# Helpers for init.sh and <os>/init.sh (sourced, not run).
#
# Must work with Bash 3.2 (macOS default before Homebrew): no mapfile, no
# associative arrays, no ${var,,}, no "${a[@]}" on empty arrays under set -u,
# only POSIX options of sed/date/…

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m==>\033[0m %s\n' "$*" >&2; exit 1; }

# package list without comments and blank lines
read_list() { sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$1"; }

# link <src> <dst>: an old link into the repo is replaced, anything else is moved to $BACKUP
link() {
    local src="$1" dst="$2" cur=""
    [[ -L "$dst" ]] && cur="$(readlink "$dst")"
    [[ "$cur" == "$src" ]] && return 0
    if [[ "$cur" == "$DOTFILES"/* ]]; then
        rm "$dst"
    elif [[ -e "$dst" || -L "$dst" ]]; then
        mkdir -p "$BACKUP"
        mv "$dst" "$BACKUP/"
        warn "Moved existing $dst to $BACKUP"
    fi
    mkdir -p "$(dirname "$dst")"
    ln -s "$src" "$dst"
    echo "   $dst -> $src"
}

# <layer>/.config/* -> ~/.config, <layer>/home/* -> ~, <layer>/bin/* -> ~/.local/bin
link_layer() {
    local dir="$DOTFILES/$1" item
    for item in "$dir/.config"/*; do link "$item" "$HOME/.config/${item##*/}"; done
    for item in "$dir/home"/*;    do link "$item" "$HOME/${item##*/}"; done
    for item in "$dir/bin"/*;     do link "$item" "$HOME/.local/bin/${item##*/}"; done
}

# a name may live in common/ or <os>/, never both
check_layers() {
    local sub item
    for sub in .config home bin; do
        for item in "$DOTFILES/$OS/$sub"/*; do
            if [[ -e "$DOTFILES/common/$sub/${item##*/}" ]]; then
                die "${item##*/} is in both common/$sub and $OS/$sub, keep only one"
            fi
        done
    done
}

vscode_dir() {
    if [[ "$OS" == macos ]]; then
        echo "$HOME/Library/Application Support/Code/User"
    else
        echo "$HOME/.config/Code/User"
    fi
}

# remove links into the repo whose target is gone (config renamed or deleted)
prune_links() {
    local l
    for l in "$HOME/.config"/* "$HOME"/* "$HOME/.local/bin"/* "$HOME/.ssh/config" "$(vscode_dir)"/*; do
        [[ -L "$l" && ! -e "$l" && "$(readlink "$l")" == "$DOTFILES"/* ]] || continue
        rm "$l"
        echo "   removed $l (target is gone)"
    done
}
