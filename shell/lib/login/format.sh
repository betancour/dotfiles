# login/format.sh — terminal detection, colours, widths, the colour ribbon
#
# Part of the login display; sourced only by shell/lib/login.sh (never by an
# rc file directly). Shared Bash/Zsh dialect: keep forks off the startup path.
#
# Needs: nothing beyond the shell; login.sh sources platform.sh first

# shellcheck disable=SC2034  # BOLD, GREEN, ... are read by login/clock.sh and login/extras.sh

# =============================================================================
# Terminal / formatting
# =============================================================================

# True when stdout is a usable interactive terminal.
_dotfiles_is_tty() {
    [ -t 1 ] && [ "${TERM:-}" != dumb ]
}

# Populate SGR color variables (caller unsets).
# ANSI-C quoting ($'...') is Bash/Zsh — zero forks vs printf.
# Sets: BOLD DIM CYAN GREEN BLUE YELLOW MAGENTA RESET  (empty if non-TTY)
# Text is one green hue so the start line matches Green Phosphor.
# The ribbon below is a separate Cruz-Diez chromatic bar.
_dotfiles_term_colors() {
    if _dotfiles_is_tty; then
        BOLD=$'\033[1m'
        DIM=$'\033[2m'
        GREEN=$'\033[32m'
        CYAN=$GREEN
        BLUE=$GREEN
        YELLOW=$GREEN
        MAGENTA=$GREEN
        RESET=$'\033[0m'
    else
        BOLD='' DIM='' CYAN='' GREEN='' BLUE='' YELLOW='' MAGENTA='' RESET=''
    fi
}

dotfiles_login_width() {
    _w=${COLUMNS:-}
    if [ -z "$_w" ] && command -v tput >/dev/null 2>&1; then
        _w=$(tput cols 2>/dev/null) || _w=
    fi
    _w=${_w:-80}
    [ "$_w" -gt 100 ] 2>/dev/null && _w=100
    [ "$_w" -lt 60 ] 2>/dev/null && _w=60
    printf '%s' "$_w"
    unset _w
}

# Single-pass pad fill (no per-character printf loop).
dotfiles_separator_line() {
    _char=${1:-=}
    _width=$2
    # printf width is spaces; expand in-shell (Bash/Zsh ${//}).
    _pad=$(printf '%*s' $((_width - 2)) '')
    _pad=${_pad// /$_char}
    printf '+%s+\n' "$_pad"
    unset _char _width _pad
}

dotfiles_center_text() {
    _text=$1
    _color=${2:-}
    _width=$3
    # Strip CSI for width math only (banner path; rare).
    _plain=$(printf '%s' "$_text" | sed 's/\x1B\[[0-9;]*[a-zA-Z]//g' 2>/dev/null || printf '%s' "$_text")
    _plen=${#_plain}
    if [ "$_plen" -gt $((_width - 4)) ]; then
        _plain=$(printf '%s' "$_plain" | cut -c1-$((_width - 7)))...
        _plen=${#_plain}
    fi
    _pad=$(( (_width - 2 - _plen) / 2 ))
    _rpad=$(( _width - 2 - _pad - _plen ))
    if [ -n "$_color" ]; then
        printf '|%*s%s%s%s%*s|\n' "$_pad" '' "$_color" "$_plain" "${RESET:-}" "$_rpad" ''
    else
        printf '|%*s%s%*s|\n' "$_pad" '' "$_plain" "$_rpad" ''
    fi
    unset _text _color _width _plain _plen _pad _rpad
}

# Chromatic displacement ribbon.
# Cruz-Diez: black and white lead-in, then two rainbow sequences separated
# and closed by black.
# Truecolor when the terminal can do it; 256- and 16-color otherwise.
# TTY only. One printf, no subprocess.
_dotfiles_color_ribbon() {
    _dotfiles_is_tty || return 0

    _df_depth=16
    case ${COLORTERM:-} in
        truecolor|24bit|24-bit) _df_depth=24 ;;
    esac
    if [ "$_df_depth" -ne 24 ]; then
        case ${TERM_PROGRAM:-} in
            iTerm.app|WezTerm|ghostty|Apple_Terminal|alacritty|kitty|vscode|WarpTerminal|Hyper)
                _df_depth=24
                ;;
        esac
    fi
    if [ "$_df_depth" -ne 24 ]; then
        case ${TERM:-} in
            *truecolor*|*24bit*|alacritty*|kitty*|ghostty*|wezterm*) _df_depth=24 ;;
            *256color*|*256colour*) _df_depth=256 ;;
        esac
    fi

    if [ "$_df_depth" -eq 24 ]; then
        printf '%b' \
            '\e[48;2;5;5;5m  '\
            '\e[48;2;255;255;255m  '\
            '\e[48;2;220;35;45m  '\
            '\e[48;2;255;110;20m  '\
            '\e[48;2;255;205;20m  '\
            '\e[48;2;100;205;65m  '\
            '\e[48;2;20;190;180m  '\
            '\e[48;2;20;105;220m  '\
            '\e[48;2;110;45;190m  '\
            '\e[48;2;5;5;5m  '\
            '\e[48;2;220;35;45m  '\
            '\e[48;2;255;110;20m  '\
            '\e[48;2;255;205;20m  '\
            '\e[48;2;100;205;65m  '\
            '\e[48;2;20;190;180m  '\
            '\e[48;2;20;105;220m  '\
            '\e[48;2;110;45;190m  '\
            '\e[48;2;5;5;5m  '\
            '\e[0m'
    elif [ "$_df_depth" -eq 256 ]; then
        printf '%b' \
            '\e[48;5;16m  '\
            '\e[48;5;231m  '\
            '\e[48;5;196m  '\
            '\e[48;5;208m  '\
            '\e[48;5;220m  '\
            '\e[48;5;46m  '\
            '\e[48;5;43m  '\
            '\e[48;5;33m  '\
            '\e[48;5;93m  '\
            '\e[48;5;16m  '\
            '\e[48;5;196m  '\
            '\e[48;5;208m  '\
            '\e[48;5;220m  '\
            '\e[48;5;46m  '\
            '\e[48;5;43m  '\
            '\e[48;5;33m  '\
            '\e[48;5;93m  '\
            '\e[48;5;16m  '\
            '\e[0m'
    else
        printf '%b' \
            '\e[40m  '\
            '\e[107m  '\
            '\e[41m  '\
            '\e[43m  '\
            '\e[103m  '\
            '\e[42m  '\
            '\e[46m  '\
            '\e[44m  '\
            '\e[45m  '\
            '\e[40m  '\
            '\e[41m  '\
            '\e[43m  '\
            '\e[103m  '\
            '\e[42m  '\
            '\e[46m  '\
            '\e[44m  '\
            '\e[45m  '\
            '\e[40m  '\
            '\e[0m'
    fi
    unset _df_depth
}

