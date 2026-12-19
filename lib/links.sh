# links.sh — the single table of "file in this repo -> place in $HOME"
# shellcheck shell=sh
#
# Every symlink the installer creates is one row of df_link_table below.
# install.sh links rows by group; uninstall.sh removes the same rows. Adding a
# tool to the dotfiles means adding a row here, nothing else.
#
# Row format (pipe separated):
#
#     group | source | destination | platform
#
#   group        which installer step owns the row: zsh bash sh git vim apps
#   source       path relative to the repository root; it must exist, a
#                missing source is reported as a failure (it means the table
#                and the repository have drifted apart)
#   destination  "~/x"       -> $HOME/x
#                "@config/x" -> ${XDG_CONFIG_HOME:-$HOME/.config}/x
#   platform     all | macos | linux | when-dir:<dir>
#                ("when-dir:~/.grok" links the row only if that directory
#                exists, i.e. the tool is installed; we do not create config
#                directories for software the machine does not have)
#
# Needs: logging.sh, common.sh, symlink.sh (df_link_file), detect.sh ($DF_OS).

df_link_table() {
    cat <<'EOF'
# --- Zsh entry points ------------------------------------------------------
# ~/.zshenv is the one file zsh always reads from $HOME. It sets ZDOTDIR, so
# zsh reads everything else from ~/.config/zsh (see shell/zsh/.zshenv).
zsh|shell/zsh/.zshenv|~/.zshenv|all
zsh|shell/zsh/.zprofile|@config/zsh/.zprofile|all
zsh|shell/zsh/.zshrc|@config/zsh/.zshrc|all
zsh|shell/zsh/.zlogin|@config/zsh/.zlogin|all
zsh|shell/zsh/.zlogout|@config/zsh/.zlogout|all

# --- Bash entry points (bash only reads $HOME; there is no XDG option) -----
bash|shell/bash/.bash_env|~/.bash_env|all
bash|shell/bash/.bash_profile|~/.bash_profile|all
bash|shell/bash/.bashrc|~/.bashrc|all
bash|shell/bash/.bash_login|~/.bash_login|all
bash|shell/bash/.bash_logout|~/.bash_logout|all

# --- POSIX sh ----------------------------------------------------------------
sh|shell/sh/.profile|~/.profile|all

# --- Git and Vim -------------------------------------------------------------
# git reads $XDG_CONFIG_HOME/git/{config,ignore} natively; vim >= 9.1.0327
# reads $XDG_CONFIG_HOME/vim/vimrc when ~/.vimrc does not exist.
git|git/gitconfig|@config/git/config|all
git|git/gitignore_global|@config/git/ignore|all
vim|vim/vimrc|@config/vim/vimrc|all

# --- Applications --------------------------------------------------------------
apps|config/starship/starship.toml|@config/starship.toml|all
apps|config/alacritty|@config/alacritty|all
apps|config/eza|@config/eza|all
apps|config/tmux/tmux.conf|@config/tmux/tmux.conf|all
apps|config/zellij|@config/zellij|all
apps|config/waybar|@config/waybar|all
apps|config/grok/config.toml|~/.grok/config.toml|when-dir:~/.grok

# Neovim: only our overlay files are linked into the LazyVim tree the user
# owns (init.lua and lazy-lock.json are never touched).
apps|config/nvim/colors/darkmodern.lua|@config/nvim/colors/darkmodern.lua|all
apps|config/nvim/colors/green-phosphor.lua|@config/nvim/colors/green-phosphor.lua|all
apps|config/nvim/lua/config/options.lua|@config/nvim/lua/config/options.lua|all
apps|config/nvim/lua/plugins/editorconfig.lua|@config/nvim/lua/plugins/editorconfig.lua|all
apps|config/nvim/lua/plugins/harpoon.lua|@config/nvim/lua/plugins/harpoon.lua|all
apps|config/nvim/lua/plugins/refactoring.lua|@config/nvim/lua/plugins/refactoring.lua|all
apps|config/nvim/lua/plugins/snacks-animated-scrolling-off.lua|@config/nvim/lua/plugins/snacks-animated-scrolling-off.lua|all
apps|config/nvim/lua/plugins/statusline.lua|@config/nvim/lua/plugins/statusline.lua|all
apps|config/nvim/lua/plugins/theme.lua|@config/nvim/lua/plugins/theme.lua|all
apps|config/nvim/plugin/after/transparency.lua|@config/nvim/plugin/after/transparency.lua|all
EOF
}

# Expand a table destination into an absolute path.
df_link_dest() {
    case $1 in
        \~/*) printf '%s/%s\n' "$HOME" "${1#\~/}" ;;
        "@config/"*) printf '%s/%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}" "${1#@config/}" ;;
        *) printf '%s\n' "$1" ;;
    esac
}

# Does a platform column apply to this machine?
df_link_platform_ok() {
    case $1 in
        all) return 0 ;;
        macos | linux) [ "${DF_OS:-}" = "$1" ] ;;
        when-dir:*) [ -d "$(df_link_dest "${1#when-dir:}")" ] ;;
        *) return 1 ;;
    esac
}

# Link every row of one group. Failures are counted (DF_N_FAILED), never
# swallowed; the group function itself always returns 0 so that `set -e` in
# install.sh cannot abort half way through the table.
df_install_links() {
    _df_il_group=$1
    while IFS='|' read -r _df_il_g _df_il_src _df_il_dest _df_il_plat; do
        case $_df_il_g in '' | '#'*) continue ;; esac
        [ "$_df_il_g" = "$_df_il_group" ] || continue
        df_link_platform_ok "$_df_il_plat" || continue
        _df_il_dest=$(df_link_dest "$_df_il_dest")
        df_link_file "${DOTFILES_ROOT}/${_df_il_src}" "$_df_il_dest" || :
    done <<EOF
$(df_link_table)
EOF
    unset _df_il_group _df_il_g _df_il_src _df_il_dest _df_il_plat
    return 0
}

# Links earlier versions put directly in $HOME. Format: old | replacement.
# An old link is removed only if it points into this repository AND its
# replacement is already linked ("-" = no replacement, remove unconditionally).
df_legacy_table() {
    cat <<'EOF'
~/.zprofile|@config/zsh/.zprofile
~/.zshrc|@config/zsh/.zshrc
~/.zlogin|@config/zsh/.zlogin
~/.zlogout|@config/zsh/.zlogout
~/.zaliases|-
~/.zfunctions|-
~/.gitconfig|@config/git/config
~/.gitignore_global|@config/git/ignore
~/.vimrc|@config/vim/vimrc
EOF
}

# Your own (untracked) override files. They move with the config, because zsh
# reads ${ZDOTDIR:-$HOME}/.zshrc.local and git includes config.local.
# Format: group | old | new
df_local_table() {
    cat <<'EOF'
zsh|~/.zshenv.local|@config/zsh/.zshenv.local
zsh|~/.zprofile.local|@config/zsh/.zprofile.local
zsh|~/.zshrc.local|@config/zsh/.zshrc.local
zsh|~/.zlogin.local|@config/zsh/.zlogin.local
zsh|~/.zlogout.local|@config/zsh/.zlogout.local
git|~/.gitconfig.local|@config/git/config.local
EOF
}

# Remove legacy links whose XDG replacement is in place.
df_retire_legacy_links() {
    while IFS='|' read -r _df_rl_old _df_rl_new; do
        case $_df_rl_old in '' | '#'*) continue ;; esac
        _df_rl_old=$(df_link_dest "$_df_rl_old")
        [ -L "$_df_rl_old" ] || continue
        if [ "$_df_rl_new" != "-" ]; then
            _df_rl_new=$(df_link_dest "$_df_rl_new")
            if [ ! -L "$_df_rl_new" ] && [ "$DOTFILES_DRY_RUN" != "1" ]; then
                log_warn "Keeping $_df_rl_old: its replacement $_df_rl_new is not linked"
                continue
            fi
        fi
        df_unlink_if_ours "$_df_rl_old" "$DOTFILES_ROOT"
    done <<EOF
$(df_legacy_table)
EOF
    unset _df_rl_old _df_rl_new
    return 0
}

# Move existing override files to their XDG location. The original is copied,
# then moved into the backup directory, so nothing is lost and a rollback can
# put it back. An override that already exists in both places is left alone.
df_migrate_local_files() {
    _df_ml_group=$1
    while IFS='|' read -r _df_ml_g _df_ml_old _df_ml_new; do
        [ "$_df_ml_g" = "$_df_ml_group" ] || continue
        _df_ml_old=$(df_link_dest "$_df_ml_old")
        _df_ml_new=$(df_link_dest "$_df_ml_new")
        [ -f "$_df_ml_old" ] && [ ! -L "$_df_ml_old" ] || continue
        if [ -e "$_df_ml_new" ]; then
            log_warn "Both $_df_ml_old and $_df_ml_new exist; merge them by hand"
            DF_N_SKIPPED=$((DF_N_SKIPPED + 1))
            continue
        fi
        if [ "$DOTFILES_DRY_RUN" = "1" ]; then
            log_dry "Would move $_df_ml_old -> $_df_ml_new (original kept in backup)"
            continue
        fi
        if ! mkdir -p "$(dirname "$_df_ml_new")" || ! cp -p "$_df_ml_old" "$_df_ml_new"; then
            log_error "Could not copy $_df_ml_old to $_df_ml_new"
            DF_N_FAILED=$((DF_N_FAILED + 1))
            continue
        fi
        df_journal_record "copy|${_df_ml_new}|${_df_ml_old}"
        df_backup_path "$_df_ml_old" >/dev/null || :
        log_success "Moved $_df_ml_old -> $_df_ml_new (original kept in backup)"
    done <<EOF
$(df_local_table)
EOF
    unset _df_ml_group _df_ml_g _df_ml_old _df_ml_new
    return 0
}

# Print every destination in the table, plus the legacy ones (all platforms),
# one per line. uninstall.sh uses this so it cannot forget a link we make.
df_link_all_dests() {
    df_link_table | while IFS='|' read -r _df_ad_g _df_ad_src _df_ad_dest _df_ad_plat; do
        case $_df_ad_g in '' | '#'*) continue ;; esac
        df_link_dest "$_df_ad_dest"
    done
    df_legacy_table | while IFS='|' read -r _df_ad_old _df_ad_new; do
        case $_df_ad_old in '' | '#'*) continue ;; esac
        df_link_dest "$_df_ad_old"
    done
}
