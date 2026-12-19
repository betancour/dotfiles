# tools.sh — shared tool environment (shell-agnostic parts)
#
# Loaded by: zsh/modules/tools.zsh, bash/modules/tools.bash, sh/.profile
# Needs:     platform.sh
#
# Shell-specific init (zoxide/fzf/mise shell hooks) lives in bash|zsh modules.

[ -n "${DOTFILES_TOOLS_LOADED:-}" ] && return 0
DOTFILES_TOOLS_LOADED=1

. "${DOTFILES_LIB_DIR}/platform.sh"

# Source a generated init script, regenerating when the binary is newer.
# Usage: [_DF_EVAL_SED=<sed expression>] _dotfiles_eval_cached <cache-key> <cmd> [args...]
# Example: _dotfiles_eval_cached zoxide_init zoxide init zsh
# _DF_EVAL_SED, when set, post-processes the generated script once, at cache
# time, so a fix-up costs nothing on later startups.
_dotfiles_eval_cached() {
    _df_key=$1
    shift
    _df_bin=$(command -v "$1" 2>/dev/null) || {
        unset _df_key _df_bin
        return 1
    }
    _df_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
    _df_cache="${_df_cache_dir}/${_df_key}.${DOTFILES_SHELL:-sh}"
    # Use cache when the binary is not newer (equal mtime counts as fresh).
    if [ -s "$_df_cache" ] && [ ! "$_df_bin" -nt "$_df_cache" ]; then
        # shellcheck source=/dev/null
        . "$_df_cache"
        unset _df_key _df_bin _df_cache_dir _df_cache
        return 0
    fi
    mkdir -p "$_df_cache_dir" 2>/dev/null || true
    if "$@" 2>/dev/null | sed -e "${_DF_EVAL_SED:-}" >"$_df_cache" && [ -s "$_df_cache" ]; then
        # shellcheck source=/dev/null
        . "$_df_cache"
        unset _df_key _df_bin _df_cache_dir _df_cache
        return 0
    fi
    rm -f "$_df_cache" 2>/dev/null || true
    unset _df_key _df_bin _df_cache_dir _df_cache
    return 1
}

# FZF default commands (shared; key-bindings sourced per-shell)
if command -v fzf >/dev/null 2>&1; then
    if command -v fd >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
    elif command -v fdfind >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --follow --exclude .git'
    elif command -v rg >/dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND="rg --files --hidden --follow --glob '!.git/*'"
    fi
    [ -n "${FZF_DEFAULT_COMMAND:-}" ] && export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    # Tokyo Night, same palette as starship / tmux / alacritty.
    export FZF_DEFAULT_OPTS='--color=fg:#c0caf5,bg:#1a1b26,hl:#bb9af7,fg+:#c0caf5,bg+:#292e42,hl+:#7dcfff,info:#7aa2f7,prompt:#7dcfff,pointer:#7dcfff,marker:#9ece6a,spinner:#9ece6a,header:#565f89,border:#414868'
fi

# lesspipe for binary-friendly less
if [ -x /usr/bin/lesspipe ]; then
    eval "$(SHELL=/bin/sh lesspipe)"
elif [ -x /opt/homebrew/bin/lesspipe.sh ]; then
    export LESSOPEN='|/opt/homebrew/bin/lesspipe.sh %s'
fi

# NVM lazy stub (shell-agnostic function; real shell completion loaded on first use)
if [ -n "${NVM_DIR:-}" ] && [ -d "$NVM_DIR" ]; then
    nvm() {
        unset -f nvm
        [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
        [ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"
        nvm "$@"
    }
fi

# Mise lazy stub — shell name taken from DOTFILES_SHELL
if [ -x "$HOME/.local/bin/mise" ]; then
    mise() {
        unset -f mise
        eval "$("$HOME/.local/bin/mise" activate "${DOTFILES_SHELL:-bash}")"
        mise "$@"
    }
fi
