# logout.sh — shared login-shell exit cleanup
#
# Loaded by: .zlogout, .bash_logout (login shells only)
# Needs:     platform.sh, history.sh, ssh-agent.sh; login.sh for the formatting helpers
#
# Sourced by .bash_logout / .zlogout.
#
# Order: compute duration → clear secrets → tear down agent →
#        history backup → ephemeral cleanup → farewell (TTY only).

[ -n "${DOTFILES_LOGOUT_LOADED:-}" ] && return 0
DOTFILES_LOGOUT_LOADED=1

. "${DOTFILES_LIB_DIR}/history.sh"
. "${DOTFILES_LIB_DIR}/ssh-agent.sh"
. "${DOTFILES_LIB_DIR}/platform.sh"

# --- Session duration ---
# Login already stored the start epoch. The end clock is a builtin.
# date(1) is only the fallback when a shell was started before that stamp
# existed, and then only the implementation this OS actually has.
_session_start=${DOTFILES_LOGIN_TIME:-unknown}
_session_end=unknown
_end_epoch=
_session_duration=unknown
# shellcheck disable=SC2154  # _df_now_* are set by dotfiles_now (platform.sh)
if dotfiles_now; then
    _session_end=$_df_now_clock
    _end_epoch=$_df_now_epoch
    unset _df_now_clock _df_now_epoch
fi
_start_epoch=${DOTFILES_LOGIN_EPOCH:-}
if [ "$_session_start" != unknown ] && [ -z "$_start_epoch" ]; then
    if is_macos; then
        _start_epoch=$(date -j -f '%Y-%m-%d %H:%M:%S' "$_session_start" +%s 2>/dev/null || true)
    else
        _start_epoch=$(date -d "$_session_start" +%s 2>/dev/null || true)
    fi
fi
if [ -n "${_start_epoch:-}" ] && [ -n "${_end_epoch:-}" ]; then
    _secs=$((_end_epoch - _start_epoch))
    if [ "$_secs" -ge 0 ] 2>/dev/null; then
        _h=$((_secs / 3600))
        _m=$(( (_secs % 3600) / 60 ))
        _s=$((_secs % 60))
        if [ "$_h" -gt 0 ]; then
            _session_duration="${_h}h ${_m}m ${_s}s"
        elif [ "$_m" -gt 0 ]; then
            _session_duration="${_m}m ${_s}s"
        else
            _session_duration="${_s}s"
        fi
        unset _h _m _s
    fi
    unset _secs
fi
unset _start_epoch _end_epoch

# --- Security: secrets and agent before any further work ---
dotfiles_clear_secret_env
dotfiles_ssh_agent_teardown

# --- History backup (shell-specific dir under XDG_STATE_HOME) ---
if [ -f "${HISTFILE:-}" ] && [ -s "$HISTFILE" ]; then
    _hist_dir="${XDG_STATE_HOME:-$HOME/.local/state}/${DOTFILES_SHELL:-shell}"
    mkdir -p "$_hist_dir"
    chmod 700 "$_hist_dir" 2>/dev/null || true
    _stamp=${_session_end:-now}
    _stamp=${_stamp//[: ]/_}
    _backup="$_hist_dir/history.bak.${_stamp}"
    if cp "$HISTFILE" "$_backup" 2>/dev/null; then
        dotfiles_secure_history_backup "$_backup"
    fi
    # Keep last 5 backups (ls -t is fine; logout is cold path).
    # shellcheck disable=SC2012  # names are our own timestamps, never odd characters
    ls -t "$_hist_dir"/history.bak.* 2>/dev/null | tail -n +6 | xargs rm -f 2>/dev/null || true
    unset _hist_dir _backup
fi

# --- Ephemeral session files (quiet background) ---
if [ -n "${DOTFILES_SESSION_ID:-}" ]; then
    _sid=$DOTFILES_SESSION_ID
    _user=${USER:-$(id -un 2>/dev/null)}
    if typeset -f dotfiles_bg_quiet >/dev/null 2>&1 \
        || declare -f dotfiles_bg_quiet >/dev/null 2>&1; then
        dotfiles_bg_quiet sh -c \
            "find /tmp -name '*${_sid}*' -user '${_user}' -delete 2>/dev/null"
    else
        ( find /tmp -name "*${_sid}*" -user "$_user" -delete 2>/dev/null ) &
        disown "$!" 2>/dev/null || true
    fi
    unset _sid _user
fi

# --- Farewell (interactive terminals only) ---
if [ -t 1 ] && [ "${TERM:-}" != dumb ]; then
    # Formatting helpers live in login.sh (side-effect free when only sourced).
    if ! typeset -f dotfiles_separator_line >/dev/null 2>&1 \
        && ! declare -f dotfiles_separator_line >/dev/null 2>&1; then
        # shellcheck source=/dev/null
        . "${DOTFILES_LIB_DIR}/login.sh"
    fi

    _WIDTH=$(dotfiles_login_width)
    if typeset -f _dotfiles_term_colors >/dev/null 2>&1 \
        || declare -f _dotfiles_term_colors >/dev/null 2>&1; then
        _dotfiles_term_colors
    else
        # shellcheck disable=SC2034  # colours are read by the helpers below
        BOLD='' GREEN='' CYAN='' YELLOW='' RESET=''
    fi

    echo
    dotfiles_separator_line '=' "$_WIDTH"
    dotfiles_center_text "Goodbye, ${USER:-user}!" "${BOLD}${GREEN}" "$_WIDTH"
    dotfiles_separator_line '-' "$_WIDTH"
    dotfiles_center_text "Session ended: ${_session_end}" "$GREEN" "$_WIDTH"
    dotfiles_center_text "Session duration: ${_session_duration}" "$GREEN" "$_WIDTH"
    dotfiles_separator_line '=' "$_WIDTH"
    echo

    unset _WIDTH BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET
fi

unset _session_start _session_end _session_duration
