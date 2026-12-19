# Dotfiles

Portable, production-grade shell configuration for **Linux** and **macOS**, shared by **Bash**, **Zsh**, and **POSIX sh**.

One real Git repository at **`~/.dotfiles`** is the single source of truth. Every configuration file under `$HOME` is a symbolic link into that repository. This is the traditional Unix dotfiles layout.

## Quick start

```sh
git clone https://github.com/betancour/dotfiles.git ~/.dotfiles
cd ~/.dotfiles

# Preview changes
./install.sh --dry-run

# Install for your current login shell (auto-detect) + dependencies
./install.sh

# Or via Make
make install

exec "$SHELL" -l
```

The repository **must** live at `~/.dotfiles` as a real directory (not a symlink). If you run the installer from another path, it refuses or offers to move the repository to `~/.dotfiles` before proceeding.

## Model

| Location | Role |
|----------|------|
| `~/.dotfiles/` | Real Git repository (single source of truth) |
| `~/.dotfiles/.git` | Git metadata |
| `~/.config/zsh/.zshrc`, `~/.config/git/config`, … | Symlinks → files inside `~/.dotfiles` |

There is no second copy of the repository under `~/dotfiles`, `~/Development`, or elsewhere.

Example home links after install:

```text
~/.zshenv                 → ~/.dotfiles/shell/zsh/.zshenv        (sets ZDOTDIR; the only zsh file in $HOME)
~/.config/zsh/.zshrc      → ~/.dotfiles/shell/zsh/.zshrc
~/.config/zsh/.zprofile   → ~/.dotfiles/shell/zsh/.zprofile
~/.config/zsh/.zlogin     → ~/.dotfiles/shell/zsh/.zlogin
~/.config/zsh/.zlogout    → ~/.dotfiles/shell/zsh/.zlogout
~/.config/git/config      → ~/.dotfiles/git/gitconfig
~/.config/git/ignore      → ~/.dotfiles/git/gitignore_global
~/.config/vim/vimrc       → ~/.dotfiles/vim/vimrc
~/.config/alacritty       → ~/.dotfiles/config/alacritty
~/.config/eza             → ~/.dotfiles/config/eza
~/.config/starship.toml   → ~/.dotfiles/config/starship/starship.toml
~/.config/tmux/tmux.conf  → ~/.dotfiles/config/tmux/tmux.conf
~/.config/zellij          → ~/.dotfiles/config/zellij
~/.grok/config.toml       → ~/.dotfiles/config/grok/config.toml
```

The complete list is one table, [`lib/links.sh`](lib/links.sh). The installer, the uninstaller and a test all read it.

### XDG Base Directory layout

Configuration lives under `~/.config`, state (history, viminfo) under `~/.local/state`, caches under `~/.cache`. A few files cannot move because the tool offers no way to: the Bash entry points (`~/.bashrc`, `~/.bash_profile`, …), `~/.zshenv` (it is how zsh finds `~/.config/zsh`), `~/.ssh`, and tools that ignore XDG (`~/.claude`, `~/.vscode`, `~/.m2`, `~/.java-tools`). [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#xdg-base-directory-compliance) lists which environment variables redirect the rest.

Third-party installers that append to `~/.zshrc` or `~/.zprofile` now write files zsh no longer reads. That is intended; the PATH entries they add are already managed in `shell/lib/path.sh`.

Grok credentials stay in `~/.grok/auth.json` and are never tracked. `~/.config/nvim` is a LazyVim tree; the installer links overlay files (Tokyo Night colorscheme, statusline, harpoon, …) into it.

## What the installer does

| Step | Behavior |
|------|----------|
| Preflight | Validates `HOME`, layout, required utilities |
| Detect | OS, architecture, package manager, privileges, default shell |
| Repository root | Requires `~/.dotfiles` (physical dir); offers to move if run elsewhere |
| Dependencies | Installs CLI tools via apt/dnf/yum/pacman/zypper/apk/brew |
| Shell config | Symlinks entry points (or `--append` managed blocks) |
| Git / Vim / Starship / Alacritty / tmux / Zellij / Waybar / Grok / Neovim overlay | Config links |
| Journal | Records actions for rollback / uninstall |

### Shell targets

```sh
./install.sh              # auto (from $SHELL)
./install.sh zsh
./install.sh bash
./install.sh sh           # POSIX .profile
./install.sh both         # bash + zsh
./install.sh all          # bash + zsh + sh
```

### Safety options

```sh
./install.sh --dry-run          # no mutations
./install.sh --force            # backup + replace conflicts
./install.sh --yes              # non-interactive; auto-move repo to ~/.dotfiles if needed
./install.sh --append           # keep existing rc files; inject source block
./install.sh --skip-deps        # config only
./install.sh --only-deps        # packages only
./install.sh --no-optional      # skip starship / shellcheck
./install.sh -v                 # verbose
```

Existing files are **never overwritten** without `--force`, `--yes`, or an interactive confirmation. Backups go to `~/.dotfiles_backups/<timestamp>/`.

The installer is idempotent: a second run reports `0 created`, changes nothing, and writes no new journal (a test enforces it). The summary counts links as created / unchanged / skipped / failed, and the exit status is non-zero if any link failed. Your own `*.local` override files from older layouts are moved to their XDG location, with the original kept in the backup directory.

### Uninstall

```sh
./uninstall.sh
./uninstall.sh --dry-run
make uninstall
```

Removes managed symlinks and managed blocks. Leaves the repository at `~/.dotfiles`, `*.local` overrides, and installed packages intact.

## Repository layout

```
~/.dotfiles/                   # real Git repository (canonical source of truth)
├── install.sh                 # main installer (POSIX sh)
├── Brewfile                   # macOS packages (brew bundle)
├── uninstall.sh               # safe removal
├── bootstrap/                 # enforces ~/.dotfiles as the real repo root
├── lib/                       # installer modules
│   ├── common.sh
│   ├── logging.sh
│   ├── detect.sh
│   ├── package.sh
│   ├── deps.sh
│   ├── symlink.sh
│   ├── links.sh               # the table: repo file -> place in $HOME
│   ├── managed.sh
│   ├── shell_install.sh
│   └── rollback.sh
├── shell/                     # shell runtime (source of truth for rc files)
│   ├── lib/                   # SHARED runtime (bash + zsh); lib/login/ = login display
│   ├── bash/
│   ├── zsh/
│   ├── sh/
│   ├── .zaliases
│   └── .zfunctions
├── config/                    # app configs (XDG-style)
│   ├── nvim/          # LazyVim overlay (Tokyo Night, harpoon, …)
│   ├── alacritty/     # Tokyo Night theme (symlink → ~/.config/alacritty)
│   ├── grok/          # Grok Build config.toml (no credentials)
│   ├── zellij/
│   ├── tmux/
│   ├── starship/
│   ├── terminal/
│   └── …
├── git/                       # gitconfig + global gitignore
├── vim/
├── scripts/install.sh
├── docs/
│   ├── ARCHITECTURE.md
│   ├── MAINTAINING.md      # where do I change X? + conventions
│   └── HARPOON.md          # Neovim Harpoon keymap contract
└── Makefile
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for boot order and design decisions. Harpoon maps: [docs/HARPOON.md](docs/HARPOON.md).

## Tests

The behavioral contract lives in [`tests/`](tests/README.md). After a configuration change:

```sh
./tests/run.sh
```

`make test` is the same command. Recorded baselines change only when you mean them to:

```sh
./tests/run.sh --update-baseline
```

A change is not complete until the harness passes. The optional Git hook is documented in `tests/README.md` and is not installed automatically.

## Dependencies

The installer detects the OS package manager and installs:

| Logical name | Purpose | Fallback if missing |
|--------------|---------|---------------------|
| `zoxide` | smarter `cd` | builtin `cd` |
| `fzf` | fuzzy finder | — |
| `ripgrep` | search | `grep` |
| `fd` | find | — (`fdfind` on Debian) |
| `bat` | richer `cat` | `cat` (`batcat` on Debian) |
| `eza` | richer `ls` | `ls` / `exa` |
| `direnv` | per-directory env | — |
| `bash-completion` / `zsh-completions` | completions | — |
| `starship` | prompt (optional) | built-in git prompt |
| `git`, `curl` | core | — |

Supported managers: **apt**, **dnf**, **yum**, **pacman**, **zypper**, **apk**, **brew**.

On macOS the list is the [`Brewfile`](Brewfile) (`brew bundle`); `brew bundle check --file=Brewfile` shows what is missing without installing anything.

## Customization

Machine-specific settings belong in local files (never commit secrets):

```sh
$EDITOR ~/.config/zsh/.zshrc.local      # Bash: ~/.bashrc.local, sh: ~/.profile.local
$EDITOR ~/.config/git/config.local      # name, email
```

Feature flags (export in a `*.local` file):

| Variable | Default | Purpose |
|----------|---------|---------|
| `DOTFILES_SHOW_LOGIN_INFO=1` | off | Login system banner |
| `DOTFILES_SHOW_DEV_STATUS=1` | off | Git/Node summary on login |
| `DOTFILES_SSH_ADD_CONFIRM=1` | off | Confirm each `ssh-add` |
| `DOTFILES_USE_OMZ=1` | off | Load the Oh My Zsh framework (slow; standalone plugins are the default) |

On every top-level terminal start you also get a compact start line (always on): session start time, system uptime since last reboot, and shell ready time.

## Make targets

```sh
make install          # auto-detect shell
make install-zsh
make install-bash
make install-sh
make install-both
make install-all
make install-deps
make install-java-tools   # latest stable Maven + Gradle → ~/.java-tools
make update-java-tools    # same; upgrades only when a newer release exists
make java-tools-status
make dry-run
make uninstall
make validate         # syntax-check all shell files + installer
make lint             # shellcheck; any finding fails
make test             # the behavioural contract (tests/run.sh)
make hooks            # opt in: run the contract before every commit
make clean            # remove broken symlinks in $HOME
```

## Java tools (Maven + Gradle)

Maven and Gradle are **not** installed by `./install.sh` and are **never** updated at shell startup. Install or upgrade them on demand:

```sh
make install-java-tools          # or: install-java-tools
make update-java-tools           # same script; skips when already current
scripts/install-java-tools.sh --dry-run
scripts/install-java-tools.sh status
```

The script discovers the latest **stable** Maven (GA versions from Maven Central metadata; previews such as 4.0.0-rc are skipped) and the latest **stable** Gradle (official `services.gradle.org/versions/current` JSON), verifies checksums, and installs under `~/.java-tools/`. `MAVEN_HOME`, `GRADLE_HOME`, and `PATH` are set by `shell/lib/environment.sh` and `shell/lib/path.sh` when those directories exist.

## Performance

Startup stays lean by default. Interactive zsh starts in about 30 ms on an M-series Mac (`zsh -f` alone is about 4 ms); `tests/baseline/timing.env` records the numbers and the suite fails when they regress by more than 30 % and 10 ms.

- No login banners or docker probes unless enabled
- Lazy NVM / mise / pyenv / rbenv stubs; bun and kubectl completions load on first Tab
- Oh My Zsh framework off unless `DOTFILES_USE_OMZ=1` (avoids a second `compinit`)
- Cached `starship` / `zoxide` / `direnv` init scripts, rebuilt when the binary is newer
- Single-pass PATH construction
- One completion dump per zsh version, trusted for 24 h (`compinit -C`), then audited and refreshed once; byte-compiled
- Starship used only when installed; otherwise lightweight git prompts

What was measured and deliberately left eager: autosuggestions and syntax highlighting (about 1 ms together).

Profile Zsh startup:

```sh
ZSH_PROFILE_STARTUP=1 zsh -i -c 'zprof; exit'
```

## Documentation

- [Maintaining](docs/MAINTAINING.md) — where do I change X? conventions, how to make a change
- [Architecture](docs/ARCHITECTURE.md) — structure, boot sequence, installer design
- `config/terminal/.zshrc.local.template` / `.bashrc.local.template` — local examples

## License

[MIT](LICENSE)
