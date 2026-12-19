# Plugins: Arch /usr/share/zsh/plugins/<name>, Homebrew $HOMEBREW_PREFIX/share/<name>
load_plugin() {
    local dir
    for dir in /usr/share/zsh/plugins/$1 ${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/share/$1}; do
        [[ -r $dir/$1.zsh ]] && { source $dir/$1.zsh; return }
    done
}

# History
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
mkdir -p "${HISTFILE:h}"
HISTSIZE=50000
SAVEHIST=50000
setopt share_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks

# General
setopt auto_cd
setopt interactive_comments
setopt no_beep
bindkey -e
WORDCHARS=${WORDCHARS//\//} # Ctrl+W stops at /

# Up/down: history matching what is typed
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
# Ctrl+arrows by word, Delete/Home/End
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[3~' delete-char
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line

# Completion
# Homebrew completions are not on the fpath of the macOS system zsh
if [[ -n $HOMEBREW_PREFIX ]]; then
    fpath=($HOMEBREW_PREFIX/share/zsh-completions $HOMEBREW_PREFIX/share/zsh/site-functions $fpath)
fi
autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'   # case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{blue}-- %d --%f'
zmodload zsh/complist
bindkey -M menuselect '^[[Z' reverse-menu-complete          # Shift+Tab

# Aliases
if [[ $OSTYPE == darwin* ]]; then
    export CLICOLOR=1   # BSD ls has no --color
    alias ll='ls -lah'
else
    alias ls='ls --color=auto'
    alias ll='ls -lah --color=auto'
fi
alias grep='grep --color=auto'
alias vim='nvim'

if command -v timeshift &>/dev/null; then
    update() {
        local keep=4 old
        # snapshot folders are named by date, so ls lists the oldest first
        for old in $(sudo ls /timeshift/snapshots 2>/dev/null | head -n -$((keep - 1))); do
            sudo timeshift --delete --snapshot "$old" --scripted
        done
        sudo timeshift --create --comments "before update" --scripted && paru
    }
fi

# fzf: Ctrl+R history, Ctrl+T files, Alt+C directories
command -v fzf &>/dev/null && source <(fzf --zsh)

load_plugin zsh-autosuggestions
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

command -v starship &>/dev/null && eval "$(starship init zsh)"

# must be loaded last
load_plugin zsh-syntax-highlighting
