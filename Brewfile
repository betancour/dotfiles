# Brewfile — macOS packages the dotfiles configure or call.
#
#   brew bundle --file=~/.dotfiles/Brewfile        # install what is missing
#   brew bundle check --file=~/.dotfiles/Brewfile  # report only, change nothing
#
# install.sh runs this on macOS (unless --skip-deps). Linux uses lib/package.sh.
#
# Rule for adding a line: some file in this repository must configure the
# tool or call it, and the shell must still start without it (aliases.sh and
# tools.sh already fall back). Language runtimes (node, openjdk, ruby, uv, go)
# are a per-machine choice and are deliberately NOT listed; path.sh finds
# whichever Homebrew keg exists.

# --- Shell experience (shell/zsh/modules/{plugins,tools,completion}.zsh) ------
brew "zoxide"
brew "fzf"
brew "ripgrep"
brew "fd"
brew "bat"
brew "eza"
brew "direnv"
brew "zsh-completions"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "bash-completion@2"

# Optional: skipped by `./install.sh --no-optional` (sets DOTFILES_WITH_OPTIONAL=0).
if ENV["DOTFILES_WITH_OPTIONAL"] != "0"
  brew "starship"   # prompt, config/starship/starship.toml
  brew "shellcheck" # `make lint`
end

# --- Referenced by tracked config ------------------------------------------
brew "git-lfs"      # git/gitconfig declares the lfs filter as required
brew "gh"           # git/gitconfig credential helper
brew "tmux"         # config/tmux/tmux.conf
brew "lazygit"      # alias lzg in shell/lib/aliases.sh
