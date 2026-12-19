# AGENTS.md

Dotfiles for Arch Linux + Hyprland and macOS.

## Rules

- Edit only here, the files in the home directory are symlinks.
- Config for both systems → `common/`, otherwise `arch/` or `macos/`. Handle
  small differences inside the config, don't duplicate it.
- Whatever runs on macOS must work with Bash 3.2 and BSD tools. macOS can't be
  tested here: report such changes as untested.
- New program → package in that system's package list. Setting without a
  file → `init.sh`. Everything must be safe to run again.
- Everything in English: docs, comments, script output, commit messages.
- Commit after every change, one commit per change, short message. Don't
  push unless asked.
- No AI attribution in commits or PRs (no `Co-Authored-By`, no
  "Generated with").
- No secrets (GitHub token, SSH keys). Commits are signed: if signing fails,
  ask for `ssh-add`, never commit unsigned.
- Hyprland: `hyprland.lua` is Lua; afterwards `hyprctl reload` and
  `hyprctl configerrors`. Changed a shortcut → update `keybinds.txt` in the
  same commit.
- New search sources go into Spotlight, no second picker window. New in
  Waybar → also a Spotlight entry.
- Colors: Tokyonight, always light and dark, hooked into `theme.sh`.

## Docs and comments

Less is better. Whatever the files and code already show is not repeated.

- `README.md` only has what a user needs: what this is, installation, and
  usage that isn't obvious. No folder or file lists, no tables of shortcuts,
  colors or options, no explanation of how scripts work inside.
- A change touches the README only if a user would otherwise miss it, and
  then with one line. Most changes need no README change at all.
- No new docs files (no README per config, no notes, no changelog).
- Comments explain *why*, never *what*. One line, only where the code would
  otherwise be surprising. No section banners, no template or example
  comments, no commented-out code.
- Commit messages: one short line.
