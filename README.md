# .dotfiles

My personal dotfiles for Arch Linux with Hyprland and macOS, Tokyonight
everywhere, light and dark.

The setup includes configurations for:

- [Hyprland](https://hypr.land/) with [Waybar](https://github.com/Alexays/Waybar), [dunst](https://dunst-project.org/) and a Spotlight-style launcher (Arch)
- [kitty](https://sw.kovidgoyal.net/kitty/) and [Ghostty](https://ghostty.org/)
- [Neovim](https://neovim.io/)
- [tmux](https://github.com/tmux/tmux)
- Zsh with [Starship](https://starship.rs/)
- Git with SSH-signed commits and the [GitHub CLI](https://cli.github.com/)

Kept for later, config only:
[i3](https://i3wm.org/), [i3status](https://i3wm.org/i3status/),
[Alacritty](https://alacritty.org/) and Visual Studio Code.

## Installation

```sh
# Arch:  sudo pacman -S git
# macOS: xcode-select --install
git clone https://github.com/nilsleifeld/.dotfiles.git ~/.dotfiles
~/.dotfiles/init.sh
```

`init.sh` installs the packages (pacman/paru or Homebrew), links the configs
and applies the settings. It is safe to run again; `init.sh link` only sets
the links. Log out and back in once afterwards.

`common/` is used on both systems, `arch/` and `macos/` only on their own.

## Usage

- **Theme:** Dark, Light or System (light between sunrise and sunset).
  Arch: Spotlight or Waybar, macOS: `theme.sh dark|light` (no System).
- **Spotlight (Arch):** Super + Space. Type `?` to list all shortcuts.
- **tmux:** prefix Ctrl + Space, install plugins once with prefix + I.
- **SSH:** the key asks for its passphrase on first use after login. A failing
  commit means the key is locked: run `ssh-add`.
- **GitHub:** add the public key as a signing key too, for "Verified" commits.
