# Maintaining the dotfiles

Written for whoever opens this repository in six months, including you.

## Where do I change X?

| I want to… | Change | Notes |
|------------|--------|-------|
| Link a new tool's config into `$HOME` | one row in [`lib/links.sh`](../lib/links.sh), plus the file under `config/` | install, uninstall and a test read the same table |
| Add or change an alias | `shell/lib/aliases.sh` | shared by Bash and Zsh; guard with `command -v` |
| Add a shell function | `shell/lib/functions.sh`, and its name in `help()` | |
| Set an environment variable or redirect a tool to XDG | `shell/lib/environment.sh` | |
| Change PATH order | `shell/lib/path.sh` | list is highest priority first; one pass, no duplicates |
| Zsh option, key binding, completion | `shell/zsh/modules/{options,keybindings,completion}.zsh` | Bash twins are in `shell/bash/modules/` |
| Run something once per login | `shell/lib/profile.sh` | login shells only |
| Change what prints at start | `shell/lib/login/` (`format`, `clock`, `extras`) | the compact start line must stay fork-free |
| Change the prompt | `config/starship/starship.toml` | |
| Change theme colours | `config/{starship,tmux,alacritty,zellij,bat,eza,nvim}`, `shell/lib/tools.sh` (fzf) | Tokyo Night is the active palette |
| Change Git defaults | `git/gitconfig` | your identity is in `~/.config/git/config.local`, untracked |
| Add a macOS package | [`Brewfile`](../Brewfile) | add a comment saying which file needs it |
| Add a Linux package | `lib/deps.sh` and `lib/package.sh` | |
| A tweak for this machine only, or a secret | `~/.config/zsh/.zshrc.local` | never tracked |
| Find out why startup is slow | `ZSH_PROFILE_STARTUP=1 zsh -i -c exit` | compare with `tests/baseline/timing.env` |

## Making a change

```sh
make validate lint     # syntax, ShellCheck (any finding fails)
./tests/run.sh         # the behavioural contract, about 15 s
git diff               # read it
```

If the suite fails because the behaviour *should* change (a colour, an alias, a PATH entry), change the assertion and refresh the baseline in the same commit:

```sh
./tests/run.sh --update-baseline   # then read the diff of tests/baseline/
```

Do not weaken a test to make a bad change pass. `make hooks` runs the suite before every commit.

## Conventions

- **Indent** 4 spaces in shell files (`.editorconfig`).
- **Headers.** Every module starts with its name and purpose, then `Loaded by:` and `Needs:`. If you add a module, fill both lines in; they are the dependency map.
- **Names.** Public functions `dotfiles_*`; private helpers `_dotfiles_*`; temporary variables `_df_*`. POSIX sh and shared code have no `local`, so **unset every temporary** you create. The shell shares one namespace.
- **Dialects.** `lib/` and `install.sh` are POSIX `sh`. `shell/lib/` must parse in Bash 3.2 and Zsh. `shell/zsh/` may use Zsh features; `shell/bash/` may use Bash 3.2 features.
- **Comments say why**, not what: the constraint, the bug, the number that was measured.
- **No silent failures.** `|| true` needs a reason in a comment next to it. Installer steps count their failures.
- **Speed.** Do not fork on the interactive startup path. Cache generated init scripts (`_dotfiles_eval_cached`) and load heavy completions on first use. Measure before and after; the suite holds the timing.

## Decisions worth remembering

- **`~/.zshenv` sets `ZDOTDIR`.** zsh has no other way to read its files from `~/.config/zsh`. It does so only when `~/.config/zsh/.zshrc` exists, so `--append` installs still work.
- **The link table is data, not code.** Nine copy-pasted functions drifted apart (an empty `config/eza` was still linked and documented). One table plus a test that every source exists cannot.
- **The journal is lazy.** A re-run that changes nothing must not replace the journal that describes what is really installed.
- **The completion dump is touched after the daily full run.** `compinit` does not update a still-valid dump's timestamp, so without it every shell after the first day repeated the security audit.
- **Plugins stay eager.** Autosuggestions and syntax highlighting cost about 1 ms together; deferring them was not worth the extra machinery.
- **CI runs only machine-independent checks.** The behavioural baselines record one machine's toolchain paths; `tests/run.sh --installer-only` is the part that travels.
