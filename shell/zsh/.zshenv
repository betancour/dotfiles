# .zshenv — always sourced (environment only, keep lean)
#
# This is the one startup file zsh reads from $HOME. It points ZDOTDIR at the
# XDG config directory, so .zprofile, .zshrc, .zlogin and .zlogout (and their
# *.local overrides) are read from ~/.config/zsh. ZDOTDIR is only set once
# those links exist: `install.sh --append` keeps everything in $HOME and must
# leave ZDOTDIR unset. A ZDOTDIR you exported yourself is respected.
if [[ -z "${ZDOTDIR:-}" && -r "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/.zshrc" ]]; then
    export ZDOTDIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
fi

source "${${(%):-%x}:A:h}/../lib/bootstrap.sh"
dotfiles_source_once "${DOTFILES_LIB_DIR}/environment.sh"

# HISTFILE is set in the interactive rc, after /etc/zshrc. Setting it here
# would point every script and `zsh -c` at the history file, and /etc/zshrc
# would overwrite it for interactive shells anyway.

# `[[ -r ]] && source` would leave $? = 1 when the file is absent, and
# `zsh -c exit` would then exit 1.
if [[ -r "${ZDOTDIR:-$HOME}/.zshenv.local" ]]; then
    source "${ZDOTDIR:-$HOME}/.zshenv.local"
fi
