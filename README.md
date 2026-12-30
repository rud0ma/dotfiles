# Personal Dotfiles and Scripts

[![CI](https://github.com/rud0ma/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/rud0ma/dotfiles/actions/workflows/ci.yml)
[![Full install](https://github.com/rud0ma/dotfiles/actions/workflows/full-install.yml/badge.svg)](https://github.com/rud0ma/dotfiles/actions/workflows/full-install.yml)

My personal configuration files and helper scripts, mainly for a **Windows + WSL2** setup
(Ubuntu and openSUSE Tumbleweed) with WezTerm as terminal. Also works on macOS (Apple Silicon)
and native Linux (Arch-based distros such as Omarchy or CachyOS, Ubuntu, openSUSE).

## Contents

| Path | Description |
|------|-------------|
| [`wezterm/`](wezterm/.wezterm.lua) | WezTerm config: Catppuccin Mocha theme, on Windows it launches WSL Ubuntu by default and has a launcher menu for Ubuntu, openSUSE Tumbleweed, pwsh, cmd and PowerShell; on Linux and macOS it starts the login shell. |
| [`tmux/`](tmux/.tmux.conf) | tmux config: prefix `Ctrl+s`, vim-style pane navigation (`h/j/k/l`), `Alt+1` to `Alt+9` jumps to a window (macOS: left Option key), mouse support, status bar on top, Catppuccin theme, TPM with `tmux-sensible`, `tmux-resurrect` and `tmux-continuum`: sessions (windows, panes, directories) are saved every 15 minutes while tmux is open and restored when it starts; save now with `Ctrl+s` `Ctrl+s`. Passes hyperlinks (OSC 8) through to the terminal. Because of mouse support, links are opened with **Shift+click** in WezTerm. |
| [`nvim/`](nvim/) | Neovim config based on [LazyVim](https://www.lazyvim.org/); plugin versions pinned in `lazy-lock.json`. |
| [`starship/`](starship/starship.toml) | Starship prompt config. |
| [`zsh/`](zsh/.zshrc) | zsh config: Homebrew, vi keymap, shared history, fzf/bat, starship, zoxide, yazi wrapper. Machine-local settings go in `~/.zshrc.local` (template: [`zsh/.zshrc.local.example`](zsh/.zshrc.local.example)). |
| [`vim/`](vim/.vimrc) | Minimal `.vimrc` (line numbers, smart case search, spaces instead of tabs). |
| [`cheat/`](cheat/) | Own cheatsheets for [cheat](https://github.com/cheat/cheat): `cheat git-workflow` (from branch to merge), `cheat git-rescue` (when something went wrong) and `cheat tmux-keys`. For general commands there is `tldr`. |
| [`git/`](git/config) | Shared git settings (`nvim` as editor), included from `~/.gitconfig`. Contains a commented example for rewriting an organization's HTTPS URLs to SSH; the real rule belongs in `~/.gitconfig`. |
| [`systemd-services/`](systemd-services/) | systemd units that update packages automatically when a WSL distro starts (apt/zypper + Homebrew). |
| [`Brewfile`](Brewfile) | Homebrew packages (CLI tools, neovim, lazygit, k9s, kubectl, azure-cli, terraform, ...); on macOS also tmux, OrbStack and WezTerm. |
| [`install.sh`](install.sh) | Sets everything up on a new machine (see below). |
| [`scripts/`](scripts/) | Small helper scripts (see below). |
| [`.githooks/`](.githooks/pre-commit) | pre-commit hook: blocks commits containing secrets ([gitleaks](https://github.com/gitleaks/gitleaks)). |
| [`.github/workflows/`](.github/workflows/) | [`ci.yml`](.github/workflows/ci.yml) on pull requests and pushes to `main`: shellcheck, zsh syntax, gitleaks over the whole history, and `install.sh --dry-run` plus `--links-only` (twice) in Ubuntu, Arch and openSUSE containers. [`macos.yml`](.github/workflows/macos.yml) runs the same `install.sh` checks on macOS after a merge to `main` that touches them. [`full-install.yml`](.github/workflows/full-install.yml) runs the complete `install.sh` in Ubuntu and macOS monthly and manually, and in Ubuntu also for pull requests that change `install.sh` or the `Brewfile` (macOS runners are scarce and would hold pull requests up). To test a branch on macOS: Actions → macOS (quick) or Full install → Run workflow. |
| [`.github/dependabot.yml`](.github/dependabot.yml) | Monthly update PRs for the GitHub Actions and the gitleaks image ([`ci/gitleaks/Dockerfile`](ci/gitleaks/Dockerfile)). |

## Installation

```bash
git clone https://github.com/rud0ma/dotfiles.git ~/github_repos/dotfiles
cd ~/github_repos/dotfiles
./install.sh
```

`install.sh` (Ubuntu/Debian via apt, openSUSE via zypper, Arch/Omarchy/CachyOS via pacman, macOS via Homebrew) does the following and can be re-run at any time:

1. Installs base packages (`zsh`, `tmux`, `vim`, `podman`, build tools), Homebrew and everything in the [`Brewfile`](Brewfile), plus Claude Code. On a native Linux desktop it also installs WezTerm. On macOS everything comes from the `Brewfile`, including tmux and WezTerm, with OrbStack instead of podman.
2. Symlinks `~/.zshrc`, `~/.tmux.conf`, `~/.vimrc`, `~/.config/nvim` and `~/.config/starship.toml` to this repo. The cheatsheets in `cheat/` are linked one by one into `~/.config/cheat/cheatsheets/personal/`, so other sheets there stay local. Existing files are moved to `*.bak.<timestamp>`. On Omarchy the nvim and starship configs are left alone (Omarchy ships and themes its own), and `.zshrc` loads Omarchy's bash aliases and functions. The WezTerm config is linked to `~/.config/wezterm/wezterm.lua` on native Linux and macOS (an existing `~/.wezterm.lua` is backed up too, because WezTerm would read it first) and copied to the Windows user profile under WSL.
3. Copies the template `~/.zshrc.local` if it doesn't exist yet (fill in your values). Adds an `[include]` of `git/config` to `~/.gitconfig`, which keeps your name and email; changes to `git/config` apply immediately. Enables the secret-scanning pre-commit hook for this repo.
4. Installs the tmux plugins (TPM, Catppuccin) and the Neovim plugins (pinned by `nvim/lazy-lock.json`).
5. Sets zsh as login shell (on macOS it already is).

Options: `--dry-run` (`-n`) only shows what would be done and changes nothing, `--links-only` only sets up the config files, `--with-services` also installs the WSL auto-update units (see below).

New Homebrew packages go into the `Brewfile` by hand (`brew bundle dump` fails on WSL because of WinGet). `scripts/brew-drift.sh` shows what is installed but missing from the `Brewfile` and vice versa.

The Catppuccin tmux theme is pinned for new installs (`CATPPUCCIN_TMUX_VERSION` in `install.sh`) because its config format changed between major versions; bump it deliberately. Existing clones are left alone.

**Shell startup:** `.zshrc` caches the output of `starship init`, `fzf --zsh` and `zoxide init` in `~/.cache/zsh/` (regenerated automatically when a tool is upgraded) and rebuilds the completion cache at most once a day. New completions after `brew install` appear within a day, or immediately after `rm ~/.zcompdump`.

**WezTerm under WSL:** WezTerm runs on Windows and can't follow WSL symlinks, so `install.sh` copies `wezterm/.wezterm.lua` to `%USERPROFILE%` (an existing file is backed up). Edit the config in the repo and re-run `./install.sh --links-only` to update it.

## macOS

Only Apple Silicon (arm64) is supported. Differences to Linux:

- **Before the first run:** `xcode-select --install` provides `git` for cloning this repo. Homebrew needs an administrator account; `install.sh` asks for the password once.
- **WezTerm already installed?** Via `brew install --cask wezterm`: nothing to do. `wezterm@nightly` conflicts with the `Brewfile`: uninstall it first. Installed by hand: Homebrew doesn't overwrite an existing `/Applications/WezTerm.app` and `install.sh` stops there. Move the old app to the trash and run it again.
- **Containers:** [OrbStack](https://orbstack.dev/) instead of podman; it needs macOS 15 or newer. Open it once to finish the setup (`open -a OrbStack`); it provides `docker` and `docker compose`, and `kind` uses it as a normal Docker. Free for personal use only, work use needs a [license](https://docs.orbstack.dev/licensing).
- **Option key in WezTerm:** the left Option key acts as Alt (`Alt+C` in fzf, Option+arrows to move by word), the right one types special characters such as `@`, `[`, `|` or `~` on a German keyboard.
- The WSL parts (`--with-services`, `wsl-*` scripts) are not used.

## WSL auto-update services

The units in `systemd-services/` run once on WSL startup (after the network is up)
and update the system packages and Homebrew.

| Distro | Units |
|--------|-------|
| Ubuntu | `wsl-apt-update.service`, `wsl-brew-update.service` |
| openSUSE Tumbleweed | `wsl-zypper-update.service`, `wsl-brew-update.service` |

Requires systemd in WSL (`/etc/wsl.conf`: `[boot]` → `systemd=true`).
Easiest: `./install.sh --with-services` (fills in `User=`/`HOME=` for the current user). Manually: **replace `YOUR_USER` in `wsl-brew-update.service` with your username first.**

```bash
sudo cp systemd-services/ubuntu/*.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable wsl-apt-update.service wsl-brew-update.service
```

See [`systemd-services/README.md`](systemd-services/README.md) for openSUSE, testing and troubleshooting.

## Scripts

| Script | Description |
|--------|-------------|
| `scripts/get_linux_info.sh` | Prints the Linux distribution name and version (`/etc/os-release`, `lsb-release` or Arch fallback). |
| `scripts/brew-drift.sh` | Compares installed Homebrew packages with the `Brewfile` (exit code 1 on differences). |
| `scripts/wsl-open-url.sh` | Opens a URL in the Windows default browser from WSL. `.zshrc` sets it as `$BROWSER` under WSL, so `az login`, `gh auth login` etc. open the browser instead of failing with WSLg's `gio`. Also available as `xdg-open` (`scripts/wsl-bin/`, first on the `PATH` under WSL only) for tools that ignore `$BROWSER`, e.g. `jf login`, yazi or lazygit; existing files are opened with their Windows default app. |
| `scripts/nauti_dark.sh` | Starts Nautilus with the Adwaita dark theme (sets the D-Bus session address, useful under WSLg). |

## License

[MIT](LICENSE), except [`nvim/`](nvim/), which is based on the LazyVim starter ([Apache 2.0](nvim/LICENSE)).
