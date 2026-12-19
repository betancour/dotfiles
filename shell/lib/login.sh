# login.sh — what an interactive shell prints and starts at login
#
# Loaded by: .zlogin / .bash_login for login shells, .zshrc / .bashrc for
#            non-login interactive shells; logout.sh reuses its formatting.
# Needs:     platform.sh, privacy.sh, ssh-agent.sh
#
# The work is split by how hot it is. login.sh only orders it:
#
#   login/format.sh  colours, widths, the ribbon      (every top-level start)
#   login/clock.sh   session id, uptime, "Ready"      (every top-level start)
#   login/extras.sh  banner, dev status, updates, tip (opt-in or rate-limited)
#
# Shared Bash/Zsh dialect. Keep forks off the compact start-line path.

[ -n "${DOTFILES_LOGIN_LIB_LOADED:-}" ] && return 0
DOTFILES_LOGIN_LIB_LOADED=1

. "${DOTFILES_LIB_DIR}/platform.sh"
. "${DOTFILES_LIB_DIR}/privacy.sh"
. "${DOTFILES_LIB_DIR}/ssh-agent.sh"

. "${DOTFILES_LIB_DIR}/login/format.sh"
. "${DOTFILES_LIB_DIR}/login/clock.sh"
. "${DOTFILES_LIB_DIR}/login/extras.sh"

# =============================================================================
# Main entry — called by .zlogin / .bash_login / non-login interactive rc
# =============================================================================

dotfiles_login() {
    # Once per shell process (login + interactive rc may both call this).
    [ -n "${DOTFILES_LOGIN_RAN:-}" ] && return 0
    DOTFILES_LOGIN_RAN=1

    # Cheap stamps first (profile may already have set them on login shells).
    dotfiles_ensure_session_start

    _tty=0
    _top=0
    _dotfiles_is_tty && _tty=1
    [ "${SHLVL:-1}" -eq 1 ] && _top=1

    # --- Display (TTY only; full banner opt-in) ---
    if [ "$_tty" -eq 1 ] && [ "$_top" -eq 1 ]; then
        if dotfiles_show_login_info; then
            dotfiles_show_system_info
        else
            # Compact path: session + uptime + ready. Keep this fast.
            dotfiles_show_start_time
        fi
    fi

    if [ "$_tty" -eq 1 ] && dotfiles_show_dev_status_enabled; then
        dotfiles_show_dev_status
    fi

    # Background update probe (top-level TTY only; rate-limited inside).
    if [ "$_tty" -eq 1 ] && [ "$_top" -eq 1 ]; then
        dotfiles_check_updates
    fi

    # Agent restore/start after display so "Ready" reflects rc load, not agent.
    # Login shells typically already have an agent from profile.sh.
    dotfiles_ssh_agent_setup

    if [ "$_tty" -eq 1 ] && [ "$_top" -eq 1 ]; then
        # ~10% of top-level sessions. Truncate float SECONDS (zsh typeset -F);
        # [ -eq ] requires an integer expression.
        _s=${SECONDS:-0}
        [ $(( (${_s%.*} + $$) % 10 )) -eq 0 ] && dotfiles_show_random_tip
        unset _s
    fi

    unset _tty _top
}

