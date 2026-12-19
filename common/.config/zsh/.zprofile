# Login shell (~/.config/zsh/.zprofile): only needed on macOS.
# Puts Homebrew programs on the PATH. Lives here and not in ~/.zshenv because
# macOS reorders the PATH in /etc/zprofile (path_helper), which runs after it.
for brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [[ -x $brew ]] && { eval "$($brew shellenv)"; break }
done
unset brew
