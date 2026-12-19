# login/clock.sh — session identity, boot/uptime collectors, the compact start line
#
# Part of the login display; sourced only by shell/lib/login.sh (never by an
# rc file directly). Shared Bash/Zsh dialect: keep forks off the startup path.
#
# Needs: login/format.sh (colours), platform.sh (dotfiles_now, is_macos)

# =============================================================================
# Session identity (cheap; shared with logout duration)
# =============================================================================

# One date(1) invocation when neither stamp exists yet.
dotfiles_ensure_session_start() {
    if [ -n "${DOTFILES_LOGIN_TIME:-}" ] && [ -n "${DOTFILES_SESSION_ID:-}" ] \
        && [ -n "${DOTFILES_LOGIN_EPOCH:-}" ]; then
        return 0
    fi
    dotfiles_now || return 0
    # shellcheck disable=SC2154  # _df_now_* are set by dotfiles_now (platform.sh)
    if [ -z "${DOTFILES_LOGIN_TIME:-}" ]; then
        DOTFILES_LOGIN_TIME=$_df_now_clock
        export DOTFILES_LOGIN_TIME
    fi
    if [ -z "${DOTFILES_LOGIN_EPOCH:-}" ]; then
        DOTFILES_LOGIN_EPOCH=$_df_now_epoch
        export DOTFILES_LOGIN_EPOCH
    fi
    if [ -z "${DOTFILES_SESSION_ID:-}" ]; then
        DOTFILES_SESSION_ID=$$_$_df_now_epoch
        export DOTFILES_SESSION_ID
    fi
    unset _df_now_clock _df_now_epoch
}

# =============================================================================
# Boot / uptime / ready collectors
# Prefer kernel interfaces and builtins; cache for the process lifetime.
# =============================================================================

# Format integer seconds → compact uptime string (no forks).
# Writes _DOTFILES_FMT (avoid $() subshell on the compact start-line path).
_dotfiles_fmt_uptime_secs() {
    _s=$1
    _DOTFILES_FMT=unknown
    [ -n "$_s" ] || { unset _s; return; }
    # Drop fractional part if any.
    _s=${_s%%.*}
    case $_s in '' | *[!0-9]*) unset _s; return ;; esac

    _d=$((_s / 86400))
    _h=$(( (_s % 86400) / 3600 ))
    _m=$(( (_s % 3600) / 60 ))

    if [ "$_d" -gt 0 ]; then
        _DOTFILES_FMT="${_d}d ${_h}h ${_m}m"
    elif [ "$_h" -gt 0 ]; then
        _DOTFILES_FMT="${_h}h ${_m}m"
    elif [ "$_m" -gt 0 ]; then
        _DOTFILES_FMT="${_m}m"
    else
        _DOTFILES_FMT="${_s}s"
    fi
    unset _s _d _h _m
}

# Format epoch → "Mon D HH:MM" with one date(1) when needed.
_dotfiles_fmt_boot_epoch() {
    _bsec=$1
    [ -n "$_bsec" ] || return 0
    # GNU date -d; BSD date -r. First success wins.
    date -d "@${_bsec}" '+%b %-d %H:%M' 2>/dev/null \
        || date -r "${_bsec}" '+%b %-d %H:%M' 2>/dev/null \
        || date -d "@${_bsec}" '+%b %e %H:%M' 2>/dev/null \
        || true
    unset _bsec
}

# Populate process-local cache: _DOTFILES_C_UPTIME, _DOTFILES_C_BOOT.
# Idempotent — subsequent calls are free.
_dotfiles_collect_boot_state() {
    [ -n "${_DOTFILES_BOOT_CACHE:-}" ] && return 0
    _DOTFILES_BOOT_CACHE=1
    _DOTFILES_C_UPTIME=unknown
    _DOTFILES_C_BOOT=

    if is_linux && [ -r /proc/uptime ]; then
        # "secs.frac idle.frac" — pure read, no fork.
        read -r _up_raw _ </proc/uptime 2>/dev/null || _up_raw=
        if [ -n "$_up_raw" ]; then
            _dotfiles_fmt_uptime_secs "$_up_raw"
            _DOTFILES_C_UPTIME=${_DOTFILES_FMT:-unknown}
            unset _DOTFILES_FMT
        fi
        unset _up_raw

        if [ -r /proc/stat ]; then
            _bsec=
            while read -r _k _v _; do
                if [ "$_k" = btime ]; then
                    _bsec=$_v
                    break
                fi
            done </proc/stat
            if [ -n "$_bsec" ]; then
                _DOTFILES_C_BOOT=$(_dotfiles_fmt_boot_epoch "$_bsec")
                # Trim accidental whitespace without xargs.
                _DOTFILES_C_BOOT=${_DOTFILES_C_BOOT#"${_DOTFILES_C_BOOT%%[![:space:]]*}"}
                _DOTFILES_C_BOOT=${_DOTFILES_C_BOOT%"${_DOTFILES_C_BOOT##*[![:space:]]}"}
            fi
            unset _bsec _k _v
        fi

    elif is_macos; then
        # One sysctl: "{ sec = N, usec = M } Day Mon D HH:MM:SS YYYY"
        _raw=$(sysctl -n kern.boottime 2>/dev/null) || _raw=
        if [ -n "$_raw" ]; then
            # Epoch seconds via parameter expansion (no sed/awk).
            _tmp=${_raw#*sec = }
            _bsec=${_tmp%%,*}
            _bsec=${_bsec%% *}
            case $_bsec in
                '' | *[!0-9]*) _bsec= ;;
            esac
            if [ -n "$_bsec" ]; then
                if [ -n "${EPOCHSECONDS:-}" ]; then
                    _now=$EPOCHSECONDS
                elif [ -n "${_df_now_epoch:-}" ]; then
                    _now=$_df_now_epoch
                else
                    dotfiles_now && _now=$_df_now_epoch
                fi
                _dotfiles_fmt_uptime_secs $((_now - _bsec))
                _DOTFILES_C_UPTIME=${_DOTFILES_FMT:-unknown}
                unset _now _DOTFILES_FMT
            fi
            # Human boot time from trailing calendar fields after '}'.
            # kern.boottime: "{ sec = N, usec = M } Day Mon D HH:MM:SS YYYY"
            _rest=${_raw#*\}}
            _rest=${_rest#"${_rest%%[![:space:]]*}"}
            # Zsh does not word-split unquoted params; ${=...} forces it.
            if [ -n "${ZSH_VERSION:-}" ]; then
                # shellcheck disable=SC2086,SC2296
                set -- ${=_rest}
            else
                # shellcheck disable=SC2086
                set -- $_rest
            fi
            # $1=Weekday $2=Mon $3=Day $4=HH:MM:SS $5=Year
            if [ "$#" -ge 4 ]; then
                _t=$4
                _hh=${_t%%:*}
                _restt=${_t#*:}
                _mm=${_restt%%:*}
                _DOTFILES_C_BOOT="$2 $3 ${_hh}:${_mm}"
                unset _t _hh _restt _mm
            fi
            unset _tmp _bsec _rest
        fi
        unset _raw

        # Fallback if sysctl missing.
        if [ "${_DOTFILES_C_UPTIME}" = unknown ] && command -v uptime >/dev/null 2>&1; then
            _u=$(uptime 2>/dev/null) || _u=
            _u=${_u#*up }
            _u=${_u%%,*}
            _u=${_u#"${_u%%[![:space:]]*}"}
            _u=${_u%"${_u##*[![:space:]]}"}
            _DOTFILES_C_UPTIME=${_u:-unknown}
            unset _u
        fi

    else
        # Generic: uptime(1) text scrape.
        if command -v uptime >/dev/null 2>&1; then
            _u=$(uptime 2>/dev/null) || _u=
            _u=${_u#*up }
            _u=${_u%%,*}
            _u=${_u#"${_u%%[![:space:]]*}"}
            _u=${_u%"${_u##*[![:space:]]}"}
            _DOTFILES_C_UPTIME=${_u:-unknown}
            unset _u
        fi
        if command -v who >/dev/null 2>&1; then
            _bt=$(who -b 2>/dev/null) || _bt=
            # "         system boot  2026-07-02 08:13" or similar
            _bt=${_bt##*boot }
            _bt=${_bt#"${_bt%%[![:space:]]*}"}
            _DOTFILES_C_BOOT=${_bt:-}
            unset _bt
        fi
    fi

    # Last-resort boot stamp via who -b when still empty.
    if [ -z "${_DOTFILES_C_BOOT}" ] && command -v who >/dev/null 2>&1; then
        _bt=$(who -b 2>/dev/null) || _bt=
        _bt=${_bt##*boot }
        _bt=${_bt#"${_bt%%[![:space:]]*}"}
        if [ -n "${ZSH_VERSION:-}" ]; then
            # shellcheck disable=SC2086,SC2296
            set -- ${=_bt}
        else
            # shellcheck disable=SC2086
            set -- $_bt
        fi
        if [ "$#" -ge 2 ]; then
            _DOTFILES_C_BOOT="$1 $2"
        else
            _DOTFILES_C_BOOT=$_bt
        fi
        unset _bt
    fi
}

dotfiles_system_uptime() {
    _dotfiles_collect_boot_state
    printf '%s' "${_DOTFILES_C_UPTIME:-unknown}"
}

dotfiles_boot_time() {
    _dotfiles_collect_boot_state
    printf '%s' "${_DOTFILES_C_BOOT:-}"
}

# Shell-ready duration since process start (best-effort, ≤1 awk when floats needed).
dotfiles_shell_ready() {
    _ready=

    if [ -n "${ZSH_VERSION:-}" ]; then
        # Float SECONDS set in .zshrc (typeset -F). Pure zsh arithmetic — no fork.
        # Strip fractional part without zsh/mathfunc int().
        _ms=$(( SECONDS * 1000 ))
        _ms=${_ms%.*}
        if [ -n "$_ms" ] && [ "$_ms" -ge 1000 ] 2>/dev/null; then
            _tenths=$(( SECONDS * 10 ))
            _tenths=${_tenths%.*}
            _ready="$((_tenths / 10)).$((_tenths % 10))s"
            unset _tenths
        elif [ -n "$_ms" ] && [ "$_ms" -gt 0 ] 2>/dev/null; then
            _ready="${_ms}ms"
        elif [ -n "${SECONDS:-}" ]; then
            _ready="${SECONDS%.*}s"
        fi
        unset _ms

    elif [ -n "${BASH_VERSION:-}" ] && [ -n "${EPOCHREALTIME:-}" ] \
        && [ -n "${DOTFILES_SHELL_START:-}" ]; then
        # Bash has no float $(( )); one awk for both format branches.
        _ready=$(AWKPATH='' awk -v s="$DOTFILES_SHELL_START" -v e="$EPOCHREALTIME" 'BEGIN {
            d = e - s
            if (d < 0) d = 0
            if (d >= 1.0) printf "%.1fs", d
            else printf "%.0fms", d * 1000
        }' 2>/dev/null) || _ready=

    elif [ -n "${SECONDS:-}" ]; then
        _ready="${SECONDS}s"
    fi

    printf '%s' "${_ready:-}"
    unset _ready
}

# =============================================================================
# Display: compact start line (always on for SHLVL=1 TTY)
# =============================================================================

dotfiles_show_start_time() {
    dotfiles_ensure_session_start
    _dotfiles_collect_boot_state
    _ready=$(dotfiles_shell_ready)
    _dotfiles_term_colors

    _line="${CYAN}Started:${RESET} ${DOTFILES_LOGIN_TIME}"
    _line="${_line}  ${YELLOW}Uptime:${RESET} ${_DOTFILES_C_UPTIME}"
    [ -n "${_DOTFILES_C_BOOT}" ] && _line="${_line} ${DIM}(boot ${_DOTFILES_C_BOOT})${RESET}"
    [ -n "$_ready" ] && _line="${_line}  ${GREEN}Ready:${RESET} ${_ready}"

    printf '\n%s\n' "$_line"
    _dotfiles_color_ribbon
    printf '\n'
    unset _ready _line BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET
}

