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
zsh|shell/zsh/.zshenv|~/.zshenv|all
zsh|shell/zsh/.zprofile|~/.zprofile|all
zsh|shell/zsh/.zshrc|~/.zshrc|all
zsh|shell/zsh/.zlogin|~/.zlogin|all
zsh|shell/zsh/.zlogout|~/.zlogout|all
zsh|shell/.zaliases|~/.zaliases|all
zsh|shell/.zfunctions|~/.zfunctions|all

# --- Bash entry points (bash only reads $HOME; there is no XDG option) -----
bash|shell/bash/.bash_env|~/.bash_env|all
bash|shell/bash/.bash_profile|~/.bash_profile|all
bash|shell/bash/.bashrc|~/.bashrc|all
bash|shell/bash/.bash_login|~/.bash_login|all
bash|shell/bash/.bash_logout|~/.bash_logout|all
bash|shell/.zaliases|~/.zaliases|all
bash|shell/.zfunctions|~/.zfunctions|all

# --- POSIX sh ----------------------------------------------------------------
sh|shell/sh/.profile|~/.profile|all

# --- Git and Vim -------------------------------------------------------------
git|git/gitconfig|~/.gitconfig|all
git|git/gitignore_global|~/.gitignore_global|all
vim|vim/vimrc|~/.vimrc|all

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

# Print every destination in the table (all platforms), one per line.
# uninstall.sh uses this so it cannot forget a link the installer makes.
df_link_all_dests() {
    df_link_table | while IFS='|' read -r _df_ad_g _df_ad_src _df_ad_dest _df_ad_plat; do
        case $_df_ad_g in '' | '#'*) continue ;; esac
        df_link_dest "$_df_ad_dest"
    done
}
