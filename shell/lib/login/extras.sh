# login/extras.sh — opt-in banner, dev status, daily update probe, random tip
#
# Part of the login display; sourced only by shell/lib/login.sh (never by an
# rc file directly). Shared Bash/Zsh dialect: keep forks off the startup path.
#
# Needs: login/format.sh, login/clock.sh, privacy.sh (feature flags)

# =============================================================================
# Display: full system banner (opt-in via DOTFILES_SHOW_LOGIN_INFO)
# =============================================================================

dotfiles_show_system_info() {
    _WIDTH=$(dotfiles_login_width)
    dotfiles_ensure_session_start
    _dotfiles_collect_boot_state
    _ready=$(dotfiles_shell_ready)
    _dotfiles_term_colors

    _datetime=$(date '+%A, %B %d, %Y – %H:%M:%S')
    _hostname=$(hostname -s 2>/dev/null || hostname)
    _username=${USER:-$(whoami)}
    _ip=unavailable

    if is_macos; then
        _ip=$(ifconfig en0 2>/dev/null | awk '/inet / {print $2; exit}')
        [ -z "$_ip" ] && _ip=$(ifconfig en1 2>/dev/null | awk '/inet / {print $2; exit}')
    elif is_linux; then
        _ip=$(hostname -I 2>/dev/null | awk '{print $1}')
        [ -z "$_ip" ] && _ip=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7; exit}')
    fi
    [ -z "$_ip" ] && _ip=unavailable

    _load=unknown
    if is_macos; then
        # vm.loadavg → "{ 1.23 4.56 7.89 }" — avoid re-parsing uptime.
        _lr=$(sysctl -n vm.loadavg 2>/dev/null) || _lr=
        if [ -n "$_lr" ]; then
            _lr=${_lr#\{ }
            _lr=${_lr#\{}
            _load=${_lr%% *}
            _load=${_load#"${_load%%[![:space:]]*}"}
        fi
        unset _lr
    elif is_linux && [ -r /proc/loadavg ]; then
        read -r _load _ </proc/loadavg 2>/dev/null || _load=unknown
    fi

    _memory=unknown
    if is_macos && command -v vm_stat >/dev/null 2>&1; then
        # One vm_stat; awk both fields.
        _memory=$(vm_stat 2>/dev/null | awk '
            /Pages free/     { gsub(/\./,"",$3); f=$3 }
            /Pages inactive/ { gsub(/\./,"",$3); i=$3 }
            END {
                if (f != "" && i != "")
                    printf "%dMB free", (f + i) * 4096 / 1024 / 1024
            }') || _memory=unknown
        [ -z "$_memory" ] && _memory=unknown
    elif is_linux && [ -r /proc/meminfo ]; then
        _memory=$(awk '/MemAvailable/ {printf "%dMB available", int($2/1024); exit}' /proc/meminfo) \
            || _memory=unknown
        [ -z "$_memory" ] && _memory=unknown
    fi

    _disk=unknown
    if command -v df >/dev/null 2>&1; then
        _disk=$(df -h "$HOME" 2>/dev/null | awk 'NR==2 {print $4 " available (" $5 " used)"}') \
            || _disk=unknown
        [ -z "$_disk" ] && _disk=unknown
    fi

    echo
    dotfiles_separator_line '=' "$_WIDTH"
    dotfiles_center_text "Welcome back, ${_username}!" "${BOLD}${CYAN}" "$_WIDTH"
    dotfiles_separator_line '-' "$_WIDTH"
    dotfiles_center_text "$_datetime" "$GREEN" "$_WIDTH"
    dotfiles_center_text "Session start: ${DOTFILES_LOGIN_TIME}" "$GREEN" "$_WIDTH"
    if [ -n "${_DOTFILES_C_BOOT}" ]; then
        dotfiles_center_text "Uptime: ${_DOTFILES_C_UPTIME} (since ${_DOTFILES_C_BOOT}) | Load: ${_load}" "$YELLOW" "$_WIDTH"
    else
        dotfiles_center_text "Uptime: ${_DOTFILES_C_UPTIME} | Load: ${_load}" "$YELLOW" "$_WIDTH"
    fi
    [ -n "$_ready" ] && dotfiles_center_text "Shell ready: ${_ready}" "$CYAN" "$_WIDTH"
    dotfiles_center_text "Host: ${_hostname} | IP: ${_ip}" "$BLUE" "$_WIDTH"
    [ "$_memory" != unknown ] && dotfiles_center_text "Memory: ${_memory}" "$MAGENTA" "$_WIDTH"
    [ "$_disk" != unknown ] && dotfiles_center_text "Disk: ${_disk}" "$CYAN" "$_WIDTH"
    dotfiles_separator_line '=' "$_WIDTH"
    echo

    unset _WIDTH _datetime _hostname _username _ip _ready _load _memory _disk
    unset BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET
}

# =============================================================================
# Optional: dev status / updates / tips
# =============================================================================

dotfiles_show_dev_status() {
    _dotfiles_term_colors

    _out=
    if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
        _branch=$(git branch --show-current 2>/dev/null) || _branch=
        _changes=$(git status --porcelain 2>/dev/null | wc -l)
        _changes=${_changes##* }   # trim leading spaces from wc
        if [ -n "$_branch" ]; then
            _out="${_out}  ${GREEN}Git${RESET}: ${CYAN}${_branch}${RESET} - ${_changes} changes
"
        fi
        unset _branch _changes
    fi

    if [ -n "${VIRTUAL_ENV:-}" ]; then
        _out="${_out}  ${GREEN}Python${RESET}: ${CYAN}${VIRTUAL_ENV##*/}${RESET}
"
    fi

    if command -v node >/dev/null 2>&1; then
        _out="${_out}  ${GREEN}Node${RESET}: ${CYAN}$(node --version 2>/dev/null)${RESET}
"
    fi

    if [ -n "$_out" ]; then
        printf '%s\n' "${DIM}Development Status:${RESET}"
        printf '%s' "$_out"
        echo
    fi
    unset _out BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET
}

dotfiles_check_updates() {
    _check_file="${XDG_CACHE_HOME:-$HOME/.cache}/shell_update_check"
    # Session start already computed the clock. Avoid date(1) and cat(1)
    # on every top-level terminal (~6ms + a fork) just to compare a stamp.
    if [ -n "${DOTFILES_LOGIN_TIME:-}" ]; then
        _today=${DOTFILES_LOGIN_TIME%% *}
        _today=${_today//-/}
    else
        _today=$(date +%Y%m%d)
    fi
    _last=
    [ -r "$_check_file" ] && _last=$(< "$_check_file")
    if [ "$_last" = "$_today" ]; then
        unset _check_file _today _last
        return 0
    fi
    mkdir -p "${_check_file%/*}" 2>/dev/null || true
    printf '%s\n' "$_today" >"$_check_file"

    # Slow package checks: quiet background (no job-control noise).
    if is_macos && command -v brew >/dev/null 2>&1; then
        dotfiles_bg_quiet sh -c '
            _n=$(brew outdated --quiet 2>/dev/null | wc -l)
            _n=${_n##* }
            _n=${_n:-0}
            if [ "$_n" -gt 0 ] 2>/dev/null; then
                _y= _r= _d=
                if [ "$_n" -eq 1 ]; then
                    _msg="1 Homebrew update available"
                else
                    _msg="$_n Homebrew updates available"
                fi
                printf "\n%s%s%s %s(run: brew upgrade)%s\n" "$_y" "$_msg" "$_r" "$_d" "$_r"
            fi
        '
    fi
    unset _check_file _today _last
}

dotfiles_show_random_tip() {
    # Cheap entropy: seconds + pid. Truncate float SECONDS (zsh typeset -F).
    _s=${SECONDS:-0}
    _idx=$(( (${_s%.*} + $$) % 8 ))
    _dotfiles_term_colors
    case $_idx in
        0) printf '%s\n' "${DIM}Tip: Use z for smart directory jumping (zoxide)${RESET}" ;;
        1) printf '%s\n' "${DIM}Tip: Use fzf / Ctrl+T for fuzzy file finding${RESET}" ;;
        2) printf '%s\n' "${DIM}Tip: Use rg for fast text searching${RESET}" ;;
        3) printf '%s\n' "${DIM}Tip: Use bat for syntax-highlighted file viewing${RESET}" ;;
        4) printf '%s\n' "${DIM}Tip: Use gcm for quick git commits${RESET}" ;;
        5) printf '%s\n' "${DIM}Tip: Press Ctrl+R for interactive history search${RESET}" ;;
        6) printf '%s\n' "${DIM}Tip: Use .. and ... for quick directory navigation${RESET}" ;;
        7) printf '%s\n' "${DIM}Tip: Type help to see available custom commands${RESET}" ;;
    esac
    echo
    unset _s _idx BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET
}

