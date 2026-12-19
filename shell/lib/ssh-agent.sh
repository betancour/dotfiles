# ssh-agent.sh — secure SSH agent setup and teardown
#
# Loaded by: profile.sh, login.sh, logout.sh
# Needs:     platform.sh

[ -n "${DOTFILES_SSH_AGENT_LOADED:-}" ] && return 0
DOTFILES_SSH_AGENT_LOADED=1

. "${DOTFILES_LIB_DIR}/platform.sh"

DOTFILES_SSH_AGENT_ENV="${DOTFILES_SSH_AGENT_ENV:-${XDG_STATE_HOME:-$HOME/.local/state}/shell/ssh-agent.env}"
DOTFILES_SSH_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/shell"

_dotfiles_ssh_state_init() {
    [ -d "$DOTFILES_SSH_STATE_DIR" ] || mkdir -p "$DOTFILES_SSH_STATE_DIR"
    chmod 700 "$DOTFILES_SSH_STATE_DIR" 2>/dev/null || true
}

# Literal names: Zsh does not split an unquoted parameter, so a single
# variable of "id_ed25519 id_ecdsa id_rsa" was looked up as one filename.
_dotfiles_ssh_has_keys() {
    [ -d "$HOME/.ssh" ] || return 1
    for _name in id_ed25519 id_ecdsa id_rsa; do
        [ -f "$HOME/.ssh/$_name" ] && unset _name && return 0
    done
    unset _name
    return 1
}

_dotfiles_ssh_add_key() {
    _keypath="$1"
    if [ "${DOTFILES_SSH_ADD_CONFIRM:-0}" = 1 ]; then
        ssh-add -c -q "$_keypath" 2>/dev/null || true
    elif is_macos; then
        # Prefer Keychain; fall back if this ssh-add build has no Apple flag.
        ssh-add --apple-use-keychain -q "$_keypath" 2>/dev/null \
            || ssh-add -q "$_keypath" 2>/dev/null || true
    else
        ssh-add -q "$_keypath" 2>/dev/null || true
    fi
    unset _keypath
}

dotfiles_ssh_agent_write_env() {
    _dotfiles_ssh_state_init
    _saved_umask=$(umask)
    umask 077
    {
        printf "export SSH_AUTH_SOCK='%s'\n" "$SSH_AUTH_SOCK"
        printf "export SSH_AGENT_PID='%s'\n" "$SSH_AGENT_PID"
    } > "$DOTFILES_SSH_AGENT_ENV"
    chmod 600 "$DOTFILES_SSH_AGENT_ENV" 2>/dev/null || true
    umask "$_saved_umask"
    unset _saved_umask
}

dotfiles_ssh_agent_start() {
    [ -n "${SSH_AUTH_SOCK:-}" ] && return 0
    _dotfiles_ssh_has_keys || return 0

    _dotfiles_ssh_state_init
    _agent_env=$(ssh-agent -s 2>/dev/null) || return 1
    # shellcheck disable=SC2163
    eval "$_agent_env" >/dev/null || return 1
    unset _agent_env

    for _name in id_ed25519 id_ecdsa id_rsa; do
        [ -f "$HOME/.ssh/$_name" ] && _dotfiles_ssh_add_key "$HOME/.ssh/$_name"
    done
    unset _name

    [ -n "${SSH_AGENT_PID:-}" ] && dotfiles_ssh_agent_write_env
}

dotfiles_ssh_agent_restore() {
    [ -n "${SSH_AUTH_SOCK:-}" ] && return 0
    # Nothing restored. Return failure so setup falls through to start.
    [ -f "$DOTFILES_SSH_AGENT_ENV" ] || return 1

    # shellcheck source=/dev/null
    . "$DOTFILES_SSH_AGENT_ENV" 2>/dev/null || return 1
    ssh-add -l >/dev/null 2>&1 || {
        unset SSH_AUTH_SOCK SSH_AGENT_PID
        rm -f "$DOTFILES_SSH_AGENT_ENV" 2>/dev/null
        return 1
    }
}

dotfiles_ssh_agent_setup() {
    dotfiles_ssh_agent_restore || dotfiles_ssh_agent_start
}

dotfiles_ssh_agent_teardown() {
    # The agent is shared across terminals via ssh-agent.env. Closing one
    # top-level shell must not kill it for the others. Drop the env file
    # only when the recorded process is already gone.
    if [ -n "${SSH_AGENT_PID:-}" ] && ! kill -0 "$SSH_AGENT_PID" 2>/dev/null; then
        rm -f "$DOTFILES_SSH_AGENT_ENV" 2>/dev/null || true
    fi
    unset SSH_AUTH_SOCK SSH_AGENT_PID
}
