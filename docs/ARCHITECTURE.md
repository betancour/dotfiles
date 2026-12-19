# Architecture

Professional-grade multi-shell dotfiles with a modular POSIX installer.

## Design principles

1. **Do one thing well** — each library module has one job.
2. **Share by default** — Bash and Zsh load the same `shell/lib/` modules.
3. **One real repository** — `~/.dotfiles` is a physical Git directory (never a symlink); `$HOME` only holds symlinks into it. Configuration goes to XDG directories (`~/.config/...`); only files a tool refuses to move stay directly in `$HOME`.
4. **Isolate the unavoidable** — shell-specific code lives only in thin modules.
5. **POSIX where practical** — installer is pure `/bin/sh`; shared interactive code uses the Bash/Zsh common dialect.
6. **Configuration over conditionals** — feature flags in `privacy.sh` and `*.local` files.
7. **Fast startup** — no login banners, docker probes, or heavy tool init by default.
8. **Idempotent install** — correct symlinks are left alone; conflicts require confirmation or `--force`.
9. **Safe by default** — backups, journals, rollback, dry-run, never clobber without consent.
10. **Fail usefully** — preflight checks, colored logs, dependency verification.

## Canonical layout

```
~/.dotfiles/                 # physical directory — the only Git repository
~/.dotfiles/.git/            # Git metadata
~/.zshenv  →  ~/.dotfiles/shell/zsh/.zshenv      # the one zsh file in $HOME; sets ZDOTDIR
~/.config/zsh/.zshrc  →  ~/.dotfiles/shell/zsh/.zshrc
~/.config/git/config  →  ~/.dotfiles/git/gitconfig
…
```

Rules:

- `~/.dotfiles` is **not** a symbolic link.
- There is **no** second copy under `~/dotfiles`, `~/Development/dotfiles`, or similar.
- The installer verifies it is running from `~/.dotfiles`. If run elsewhere, it refuses or offers to `mv` the tree to `~/.dotfiles` (preserving history) before continuing.

## Supported platforms

| Platform | Shells            | Package managers              | Status  |
|----------|-------------------|-------------------------------|---------|
| macOS    | Bash, Zsh, sh     | brew                          | Primary |
| Linux    | Bash, Zsh, sh     | apt, dnf, yum, pacman, zypper, apk | Primary |

No separate branches. One tree serves all supported shells and OSes.

## Directory layout

```
~/.dotfiles/                   # real Git repository (canonical source of truth)
├── install.sh                 # orchestrator (CLI, traps, pipeline)
├── uninstall.sh               # reverse of install (symlinks + managed blocks)
├── Brewfile                   # macOS package list, installed with `brew bundle`
├── bootstrap/
│   └── ensure-dotfiles-home.sh  # require/move to ~/.dotfiles
├── lib/                       # installer-only modules (not sourced at shell startup)
│   ├── common.sh              # constants, paths, confirm, realpath
│   ├── logging.sh             # colors, levels, file log
│   ├── detect.sh              # OS / arch / pkg / shell / privileges
│   ├── package.sh             # manager abstraction
│   ├── deps.sh                # package sets, verify, post-link helpers
│   ├── symlink.sh             # link + backup + force policy + outcome counters
│   ├── links.sh               # THE table of repo file -> $HOME link; legacy + *.local migration
│   ├── managed.sh             # append-mode BEGIN/END blocks
│   ├── shell_install.sh       # shell / git / vim / application steps around links.sh
│   └── rollback.sh            # journal reverse
├── shell/                     # shell runtime (rc files live here)
│   ├── lib/                   # SHARED runtime — sourced by Bash and Zsh
│   │   └── login/             # login display split by heat: format, clock, extras
│   ├── bash/                  # Bash compatibility layer
│   ├── zsh/                   # Zsh compatibility layer
│   ├── sh/                    # POSIX sh profile + tools
│   ├── .zaliases
│   └── .zfunctions
├── config/                    # app configs
│   ├── nvim/               # overlay into ~/.config/nvim (Tokyo Night; green-phosphor, darkmodern selectable)
│   ├── alacritty/          # Tokyo Night active (theme.toml); other themes in themes/
│   ├── eza/                # listing theme.yml
│   ├── grok/               # ~/.grok/config.toml (auth.json is not tracked)
│   ├── zellij/
│   ├── tmux/
│   ├── starship/
│   └── terminal/
├── git/
├── vim/
├── scripts/install.sh              # compatibility wrapper
├── scripts/install-java-tools.sh   # Maven + Gradle (manual; ~/.java-tools)
└── docs/                           # ARCHITECTURE, MAINTAINING, HARPOON
```

## Installer pipeline

```
parse_args
  → preflight
  → detect (OS, arch, pkg, shell, privileges)
  → version checks
  → journal + manifest init
  → resolve repository root (require ~/.dotfiles; offer move)
  → install dependencies (unless --skip-deps)
  → install shell config (symlink | --append)
  → install git / vim / applications        (rows of lib/links.sh, counted, never `|| true`)
  → retire legacy $HOME links               (only once their XDG replacement is linked)
  → summary                                 (non-zero exit if any link failed)
```

On unexpected failure, `EXIT` trap invokes journal rollback.

### Modes

| Mode | Flag | Behavior |
|------|------|----------|
| Symlink (default) | — | Entry points in `$HOME` → repo files |
| Append | `--append` | Keep user rc files; inject managed `source` block |
| Dry-run | `--dry-run` / `-n` | Log actions only |
| Force | `--force` / `-f` | Backup + replace without prompting |
| Yes | `--yes` / `-y` | Auto-confirm prompts; auto-move repo if needed |
| Deps only | `--only-deps` | Packages only |
| Config only | `--skip-deps` | No package installs |

### Package manager mapping

Logical tool names (`zoxide`, `fd`, `bat`, …) map to distro packages (`fd-find`, `bat` / `batcat`, …). After install, Debian renames are normalized via `~/.local/bin` wrappers.

### State files

| Path | Purpose |
|------|---------|
| `~/.local/state/dotfiles/install.journal` | Ordered actions for rollback |
| `~/.local/state/dotfiles/install.manifest` | Last successful install metadata |
| `~/.local/state/dotfiles/symlinks.list` | Dest paths we created |
| `~/.local/state/dotfiles/managed.list` | Files with managed blocks |
| `~/.local/state/dotfiles/install.log` | Append-only log |
| `~/.dotfiles_backups/<ts>/` | Backed-up user files |

## Boot sequence

### Zsh (login interactive)

```
.zshenv     → (in $HOME) sets ZDOTDIR=~/.config/zsh, then bootstrap + environment
              (no HISTFILE; scripts must not touch history)
              .zprofile .zshrc .zlogin .zlogout below are read from $ZDOTDIR
.zprofile   → profile (Homebrew vars, PATH rebuild, ssh-agent, version managers)
.zshrc      → history, options, completion, plugins, prompt, tools, aliases, functions
.zlogin     → login (optional banners, update check, agent restore)
.zlogout    → logout (history backup, agent teardown, farewell)
```

### Bash (login interactive)

```
.bash_profile → bootstrap + environment + profile → .bashrc → .bash_login
.bashrc       → options, history, prompt, completion, keybindings, tools, aliases, functions
.bash_login   → login
.bash_logout  → logout
```

Non-login interactive Bash loads only `.bashrc` (which still pulls environment).

### POSIX sh (login)

```
.profile → path, editor, platform, modules/tools.sh → .profile.local
```

Provides aliases and lightweight hooks (zoxide/direnv/starship when available) without Bash/Zsh features.

## Compatibility layer

Shell-specific modules exist **only** where POSIX/shared code cannot express the feature:

| Concern        | Shared (`lib/`)     | Bash module              | Zsh module                | sh |
|----------------|---------------------|--------------------------|---------------------------|----|
| Options        | —                   | `shopt`                  | `setopt`                  | — |
| Completion     | —                   | bash-completion          | `compinit` / zstyle       | — |
| Key bindings   | —                   | readline `bind`          | ZLE `bindkey`             | — |
| Prompt         | —                   | `PS1` + git funcs        | `PROMPT` + `vcs_info`     | basic PS1 |
| Starship       | —                   | `starship init bash`     | `starship init zsh`       | best-effort |
| Plugins        | —                   | —                        | standalone / optional OMZ | — |
| Tool hooks     | fzf defaults, nvm   | zoxide/direnv/fzf bash   | zoxide/direnv/fzf zsh     | subset |
| Profile/login  | **all shared**      | thin entry points        | thin entry points         | `.profile` |

`DOTFILES_SHELL` is set in `bootstrap.sh` (`bash` | `zsh` | `sh`) so shared code can branch only when necessary.

## Feature flags

Set in environment or `*.local` files:

| Variable                    | Default | Effect                          |
|-----------------------------|---------|---------------------------------|
| `DOTFILES_SHOW_LOGIN_INFO`  | `0`     | Welcome banner with sys stats   |
| `DOTFILES_SHOW_DEV_STATUS`  | `0`     | Git/Node summary on login       |
| `DOTFILES_SSH_ADD_CONFIRM`  | `0`     | `ssh-add -c` per key            |
| `ZSH_PROFILE_STARTUP`       | unset   | Print `zprof` after `.zshrc`    |
| `DOTFILES_USE_OMZ`          | `0`     | Load the Oh My Zsh framework    |

Top-level interactive shells (`SHLVL=1`) always print a compact **start line** (session start, uptime since last reboot, shell ready time). The full welcome banner remains opt-in via `DOTFILES_SHOW_LOGIN_INFO`.

## XDG Base Directory compliance

| Kind | Location | Examples |
|------|----------|----------|
| Config | `$XDG_CONFIG_HOME` (`~/.config`) | `zsh/`, `git/`, `vim/vimrc`, `starship.toml`, `tmux/`, `alacritty/`, `nvim/` |
| State | `$XDG_STATE_HOME` (`~/.local/state`) | `zsh/history`, `vim/{viminfo,swap,undo}`, `python/history`, `less/history`, `dotfiles/` (installer journal) |
| Cache | `$XDG_CACHE_HOME` (`~/.cache`) | `zsh/.zcompdump-*`, `dotfiles/*_init.zsh`, `bat/` |
| Data | `$XDG_DATA_HOME` (`~/.local/share`) | `cargo`, `gem`, `pnpm`, `gradle`, `gnupg` … |

`environment.sh` redirects tools that honour a variable (`CARGO_HOME`, `GEM_HOME`, `NPM_CONFIG_CACHE`, `PYTHON_HISTORY`, `LESSHISTFILE`, …). zsh is moved with `ZDOTDIR`, set by the tiny `~/.zshenv`; it only sets it when `~/.config/zsh/.zshrc` exists, so `--append` installs (which keep everything in `$HOME`) are not affected.

Known exceptions, because the tool offers no choice: Bash (`~/.bashrc`, `~/.bash_profile`, `~/.bash_login`, `~/.bash_logout`, `~/.bash_env`), `~/.zshenv`, `~/.ssh`, `~/.profile` (POSIX sh), `~/.claude`, `~/.vscode`, `~/.m2`, `~/.java-tools`, `~/.dotnet`, `~/.bun`. Leftovers from before the move (`~/.npm`, `~/.zsh_history`, `~/.python_history`, `~/.viminfo`) are not deleted; remove them when you are sure.

Vim reads `~/.config/vim/vimrc` natively from 9.1.0327; on an older Vim, set `VIMINIT='source ~/.config/vim/vimrc'`.

## Local customization

Never edit tracked files for machine-specific settings. Use (untracked):

- `~/.config/zsh/.zshenv.local`, `.zprofile.local`, `.zshrc.local`, `.zlogin.local`, `.zlogout.local`
- `~/.bashrc.local`, `~/.bash_profile.local`, `~/.bash_env.local`, `~/.profile.local`
- `~/.config/git/config.local`

The installer moves older `~/.zshrc.local`-style files to the new place the first time it runs (the original goes to `~/.dotfiles_backups/`). Templates live under `config/terminal/` and `git/`.

## Performance notes

- Platform flags are computed once in `platform.sh`.
- Full login banners and docker probes are off by default (compact start/uptime line still prints on top-level terminals).
- Login collectors prefer kernel interfaces over pipelines: Linux `/proc/uptime` + `/proc/stat`, macOS `sysctl kern.boottime` (one call for uptime + boot stamp). Results are cached for the process. Uptime formatting is in-process (no `$()` subshell).
- Shell ready time uses builtins where possible (zsh float `SECONDS`; bash `EPOCHREALTIME` with a single `awk` only when floats are required).
- Formatting helpers avoid per-character `printf` loops; separators use in-shell pad expansion.
- Session stamps (`DOTFILES_LOGIN_TIME`, `DOTFILES_LOGIN_EPOCH`, `DOTFILES_SESSION_ID`) use zsh `strftime` / bash `printf %()T`. `date(1)` runs only when those builtins are missing.
- Interactive rc load order is documented in `.bashrc` / `.zshrc`: environment → history → options → UI → tools → aliases → login, then zsh syntax highlighting last, so **Ready** measures full interactive cost. History is applied after `/etc/zshrc`, which would otherwise reset `HISTFILE` and `HISTSIZE`.
- NVM, mise, pyenv, and rbenv are lazy stubs until first invocation (shims stay on PATH).
- Oh My Zsh framework is **off by default** (`DOTFILES_USE_OMZ=1` to opt in). Standalone autosuggestions / syntax-highlighting are sourced instead, including from `~/.oh-my-zsh/custom/plugins/` when present. This avoids a second `compinit`, `compaudit`, `zrecompile`, and the OMZ upgrade check.
- Zsh keeps one completion dump per zsh version (the name has no `${HOST}`: it changes with the network). The dump is trusted for 24 h (`compinit -C`, no `compaudit`); the first shell after that runs the full check once, then touches the dump so later shells do not repeat it. This was the largest single cost (about 25 ms) before it was fixed. The dump is byte-compiled and stale dumps are deleted.
- `starship init`, `zoxide init` and `direnv hook` are cached under `$XDG_CACHE_HOME/dotfiles/` until the binary is newer than the dump. The cached Starship script is post-processed once so `PROMPT2` is evaluated when shown, not forked at every start. `kubectl completion` is generated on the first Tab.
- macOS `launchctl setenv` exports only `PATH` / `EDITOR` / `LANG`, and only when that triple changed since the last login (the stamp is `~/.local/state/shell/launchctl.stamp`). The PATH published is the managed list plus system directories (`DOTFILES_PATH_PUBLISH` in `path.sh`), never whatever the parent terminal inherited.
- PATH is assembled in `path.sh` (highest priority first, duplicates and empty components dropped). Login shells run it again after macOS `path_helper`. Homebrew's `bin`/`sbin` are inserted there; startup does not call `brew shellenv`. XDG directories are created only when missing. `umask 077` applies to interactive shells, not to `zsh -c` / scripts.
- Shared modules use source-once markers to avoid re-work.
- Native git prompts are skipped when `starship` is on `PATH`. Git `core.untrackedCache` keeps `git status` (and therefore the prompt) cheap. `core.fsmonitor` is left off globally — the built-in daemon is per-repo and can stall first-prompt `git status` past Starship's `command_timeout`.

## Extending

**New shared alias/function:** edit `shell/lib/aliases.sh` or `functions.sh` (exposed via `shell/.zaliases` / `shell/.zfunctions`).

**New shell-specific option:** edit `shell/bash/modules/options.bash` or `shell/zsh/modules/options.zsh`.

**New dependency:** add logical name to `lib/deps.sh` and a mapping in `lib/package.sh` (`df_pkg_name`).

**Maven / Gradle:** not package-manager deps. `scripts/install-java-tools.sh` downloads the latest stable official archives into `~/.java-tools/` (checksum-verified, idempotent). Shell startup only exports `MAVEN_HOME` / `GRADLE_HOME` and prepends `bin` when those trees exist — no version checks, no network. Re-run the script or `make update-java-tools` to pick up a newer release.

**New OS support:** extend `lib/detect.sh` / `package.sh`; prefer capability detection over OS switches.

**New shell (e.g. fish):** not targeted — would need a separate runtime model.

## Installer quality bar

- Strict mode (`set -eu`) on entry points
- Idempotent and honest: a second run changes nothing (tested); failures are counted and reflected in the exit status
- ShellCheck-clean POSIX modules under `lib/`
- Colored, leveled logging with optional file log
- Dry-run, verbose, force, yes, append
- Privilege detection (skip system packages when impossible)
- Dependency verification after install
- Uninstall path that will not delete user `*.local` files
