# Homebrew packages. Install with: brew bundle --file=Brewfile
# (`brew bundle dump` fails on WSL because of the WinGet integration,
#  so this file is maintained by hand.)

tap "derailed/k9s", trusted: true    # third-party taps must be trusted explicitly
tap "hashicorp/tap", trusted: true

# Shell
brew "fzf"
brew "zoxide"
brew "bat"
brew "fd"
brew "ripgrep"
brew "tlrc"
brew "cheat"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "starship"
brew "yazi"

# Editor
brew "neovim"
brew "tree-sitter-cli"
brew "lazygit"
brew "gh"
brew "gitleaks"        # secret scan in the dotfiles pre-commit hook

# Languages
brew "go"
brew "node"
brew "r"

# Kubernetes / infrastructure
brew "kubernetes-cli"   # kubectl
brew "derailed/k9s/k9s"
brew "kind"
brew "hashicorp/tap/terraform"
cask "azure-cli"     # moved from formula to cask

# Installed by Homebrew on macOS only. On Linux, install.sh installs tmux, podman
# and WezTerm with the system package manager instead (apt, zypper, pacman).
if OS.mac?
  brew "tmux"
  brew "podman"          # needs a Linux VM: podman machine init --now
  brew "docker-compose"  # used by `podman compose`
  cask "wezterm"
end
