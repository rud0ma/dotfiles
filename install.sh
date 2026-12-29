#!/usr/bin/env bash
# Set up this machine from the dotfiles repo:
#   1. base packages (apt, zypper or pacman; none on macOS), Homebrew + Brewfile,
#      Claude Code, WezTerm on macOS and on a native Linux desktop
#   2. symlinks for the config files (existing files are backed up),
#      WezTerm config (WSL: copied to the Windows user profile)
#   3. tmux and nvim plugins
#   4. zsh as login shell
#
# Safe to run again: every step skips what is already done.
# Keep it compatible with bash 3.2, the version macOS ships.
#
# Usage: ./install.sh [--links-only] [--with-services] [--dry-run]
#   --links-only     only set up the config files (no packages, plugins, shell change)
#   --with-services  also install the WSL auto-update systemd units
#   --dry-run, -n    only show what would be done, change nothing

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_SUFFIX=".bak.$(date +%Y%m%d-%H%M%S)"

# Pinned versions (see install_tmux_plugins)
CATPPUCCIN_TMUX_VERSION="v2.1.3"

LINKS_ONLY=false
WITH_SERVICES=false
DRY_RUN=false

for arg in "$@"; do
    case "$arg" in
        --links-only)    LINKS_ONLY=true ;;
        --with-services) WITH_SERVICES=true ;;
        -n|--dry-run)    DRY_RUN=true ;;
        -h|--help)       sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)               echo "Unknown option: $arg (see --help)" >&2; exit 1 ;;
    esac
done

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------
info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m  !\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# Dry run: every change goes through run() (or an explicit `if $DRY_RUN`) and is
# only printed. ok_done/warn_done report a change that was made, so they stay
# silent in a dry run; the "would run" line already says what would happen.
dry()       { printf '\033[2m  would run:\033[0m %s\n' "$*"; }
run()       { if $DRY_RUN; then dry "$*"; else "$@"; fi; }
ok_done()   { $DRY_RUN || ok "$@"; }
warn_done() { $DRY_RUN || warn "$@"; }

# link <source in repo> <target>: symlink target -> source, backing up whatever is there
link() {
    local src="$DOTFILES/$1" dst="$2"
    [[ -e "$src" ]] || die "missing in repo: $1"

    if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
        ok "$dst (already linked)"
        return
    fi
    [[ -d "$(dirname "$dst")" ]] || run mkdir -p "$(dirname "$dst")"
    if [[ -e "$dst" || -L "$dst" ]]; then
        run mv "$dst" "$dst$BACKUP_SUFFIX"
        warn_done "backed up existing $dst -> $dst$BACKUP_SUFFIX"
    fi
    run ln -s "$src" "$dst"
    ok_done "$dst -> $src"
}

# copy_once <source in repo> <target>: copy a template only if the target doesn't exist
copy_once() {
    local src="$DOTFILES/$1" dst="$2"
    if [[ -e "$dst" ]]; then
        ok "$dst (exists, left untouched)"
    else
        run cp "$src" "$dst"
        warn_done "created $dst from template, edit it"
    fi
}

# clone_once <url> <dir> [tag]: clone once (at the tag, if given). An existing
# clone is left alone, so a newer manually installed version is never downgraded.
clone_once() {
    local url="$1" dst="$2" tag="${3:-}"
    if [[ -d "$dst/.git" ]]; then
        ok "$dst (already cloned, left untouched)"
    else
        run git -c advice.detachedHead=false clone -q --depth 1 ${tag:+--branch "$tag"} "$url" "$dst"
        ok_done "cloned $url${tag:+ ($tag)}"
    fi
}

# -----------------------------------------------------------------------------
# 1. Packages
# -----------------------------------------------------------------------------
is_macos() { [[ "$(uname -s)" == Darwin ]]; }
is_wsl() { [[ -n "${WSL_DISTRO_NAME:-}" ]]; }
is_omarchy() { [[ -d "$HOME/.local/share/omarchy" ]]; }

# Native Linux with a desktop (not WSL, not a headless server)
has_desktop() { ! is_macos && ! is_wsl && [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; }

# Prints the package manager of this system: apt, zypper, pacman, or brew on macOS
pkg_manager() {
    if is_macos; then
        # A terminal running under Rosetta also reports x86_64
        [[ "$(uname -m)" == arm64 ]] || die "only Macs with Apple Silicon (arm64) are supported"
        echo brew
        return
    fi
    # shellcheck source=/dev/null
    . /etc/os-release
    case " $ID ${ID_LIKE:-} " in
        *" ubuntu "*|*" debian "*) echo apt ;;
        *" opensuse"*|*" suse "*)  echo zypper ;;
        *" arch "*)                echo pacman ;;   # Arch, Omarchy, CachyOS, ...
        *) die "unsupported distribution: $ID (only apt, zypper and pacman are handled)" ;;
    esac
}

install_base_packages() {
    info "Base packages"
    if is_macos; then
        # git and the compilers come with the Xcode Command Line Tools (the Homebrew
        # installer adds them if missing), tmux and OrbStack with the Brewfile
        ok "macOS: nothing to install here"
        return
    fi
    # procps, curl, file, git + compiler toolchain: Homebrew prerequisites
    local common=(procps curl file git zsh tmux vim podman)
    case "$PKG" in
        apt)
            run sudo apt-get update
            run sudo apt-get install -y build-essential "${common[@]}"
            ;;
        zypper)
            run sudo zypper --non-interactive install -t pattern devel_basis
            run sudo zypper --non-interactive install "${common[@]}"
            ;;
        pacman)
            run sudo pacman -S --needed --noconfirm base-devel procps-ng curl file git zsh tmux vim podman
            ;;
    esac
    ok_done "base packages installed"
}

# On a native Linux desktop WezTerm runs locally; under WSL it runs on Windows,
# on macOS it comes from the Brewfile
install_wezterm_package() {
    has_desktop || return 0
    info "WezTerm"
    if command -v wezterm >/dev/null; then
        ok "already installed"
        return
    fi
    case "$PKG" in
        pacman) run sudo pacman -S --needed --noconfirm wezterm ;;
        zypper) run sudo zypper --non-interactive install wezterm ;;
        apt)
            if apt-cache show wezterm >/dev/null 2>&1; then
                run sudo apt-get install -y wezterm
            else
                warn "wezterm is not in the apt sources, see https://wezterm.org/install/linux.html"
                return
            fi
            ;;
    esac
    ok_done "wezterm installed"
}

install_brew() {
    info "Homebrew"
    local brew=/home/linuxbrew/.linuxbrew/bin/brew
    if is_macos; then brew=/opt/homebrew/bin/brew; fi
    if [[ -x "$brew" ]]; then
        ok "Homebrew already installed"
    elif $DRY_RUN; then
        dry "Homebrew install script (https://brew.sh), then: brew bundle --file=$DOTFILES/Brewfile"
        return
    else
        # The installer doesn't ask for the password in non-interactive mode. On Linux
        # sudo was already used for the base packages, on macOS this is the first time.
        if is_macos; then sudo -v; fi
        NONINTERACTIVE=1 /bin/bash -c \
            "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    eval "$("$brew" shellenv bash)"

    info "Brewfile"
    if $DRY_RUN; then
        # Lists what is missing, installs nothing (brew may refresh its download cache)
        HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --file="$DOTFILES/Brewfile" --verbose || true
        dry "brew bundle --file=$DOTFILES/Brewfile"
        return
    fi
    brew bundle --file="$DOTFILES/Brewfile"
}

install_claude() {
    info "Claude Code"
    if command -v claude >/dev/null || [[ -x "$HOME/.local/bin/claude" ]]; then
        ok "already installed (updates itself)"
    else
        if $DRY_RUN; then dry "curl -fsSL https://claude.ai/install.sh | bash"; return; fi
        curl -fsSL https://claude.ai/install.sh | bash
    fi
}

# -----------------------------------------------------------------------------
# 2. Config files
# -----------------------------------------------------------------------------
install_links() {
    info "Config files"
    link zsh/.zshrc               "$HOME/.zshrc"
    link tmux/.tmux.conf          "$HOME/.tmux.conf"
    link vim/.vimrc               "$HOME/.vimrc"
    if is_omarchy; then
        # Omarchy ships its own nvim (LazyVim) and starship configs and switches
        # their themes; keep them untouched
        ok "$HOME/.config/nvim (Omarchy: keeping its own)"
        ok "$HOME/.config/starship.toml (Omarchy: keeping its own)"
    else
        link nvim                   "$HOME/.config/nvim"
        link starship/starship.toml "$HOME/.config/starship.toml"
    fi

    # One link per cheatsheet, so other personal ones stay out of the (public) repo
    local sheet
    for sheet in "$DOTFILES"/cheat/*; do
        sheet="$(basename "$sheet")"
        link "cheat/$sheet" "$HOME/.config/cheat/cheatsheets/personal/$sheet"
    done

    # Templates with personal or machine-specific values: copied, never linked
    copy_once zsh/.zshrc.local.example "$HOME/.zshrc.local"
    install_git_config
}

# ~/.gitconfig stays machine-local (name, email) and includes the shared
# settings from the repo, so changes to git/config apply immediately
install_git_config() {
    local shared="$DOTFILES/git/config"
    if grep -qxF "$shared" < <(git config --global --get-all include.path || true); then
        ok "$HOME/.gitconfig includes git/config (already)"
    else
        run git config --global --add include.path "$shared"
        ok_done "$HOME/.gitconfig now includes $shared"
    fi
    if [[ -z "$(git config --global user.email || true)" ]]; then
        warn "set your git identity: git config --global user.name '...' && git config --global user.email '...'"
    fi

    # Secret scan (gitleaks) before every commit in this repo
    if [[ "$(git -C "$DOTFILES" config --local core.hooksPath || true)" == ".githooks" ]]; then
        ok "dotfiles pre-commit hook (already enabled)"
    else
        run git -C "$DOTFILES" config --local core.hooksPath .githooks
        ok_done "dotfiles pre-commit hook enabled (gitleaks secret scan)"
    fi
}

# WezTerm config:
#   native Linux, macOS: symlinked like the other configs
#   WSL: WezTerm runs on Windows and can't follow WSL symlinks, so the config is
#        copied to %USERPROFILE%. Edit it in the repo and re-run this script.
install_wezterm() {
    info "WezTerm config"
    if ! is_wsl; then
        # WezTerm reads ~/.wezterm.lua first, so an old one would hide the linked config
        local old="$HOME/.wezterm.lua"
        if [[ -e "$old" || -L "$old" ]]; then
            run mv "$old" "$old$BACKUP_SUFFIX"
            warn_done "backed up existing $old -> $old$BACKUP_SUFFIX"
        fi
        link wezterm/.wezterm.lua "$HOME/.config/wezterm/wezterm.lua"
        return
    fi

    local cmd winprofile dst
    cmd="$(command -v cmd.exe || echo /mnt/c/Windows/System32/cmd.exe)"
    # cd /mnt/c: cmd.exe warns about UNC paths when started from a Linux directory
    winprofile="$(cd /mnt/c 2>/dev/null && "$cmd" /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')" || true
    if [[ -z "$winprofile" || "$winprofile" == "%USERPROFILE%" ]]; then
        warn "could not determine the Windows user profile, copy wezterm/.wezterm.lua manually"
        return
    fi
    dst="$(wslpath -u "$winprofile")/.wezterm.lua"

    if cmp -s "$DOTFILES/wezterm/.wezterm.lua" "$dst"; then
        ok "$dst (up to date)"
        return
    fi
    if [[ -e "$dst" ]]; then
        run mv "$dst" "$dst$BACKUP_SUFFIX"
        warn_done "backed up existing $dst -> $dst$BACKUP_SUFFIX"
    fi
    run cp "$DOTFILES/wezterm/.wezterm.lua" "$dst"
    ok_done "copied .wezterm.lua to $dst"
}

# -----------------------------------------------------------------------------
# 3. Plugins
# -----------------------------------------------------------------------------
install_tmux_plugins() {
    info "tmux plugins"
    clone_once https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
    # Pinned: Catppuccin changed its config format between major versions.
    # To update, bump the tag and check the status bar afterwards.
    clone_once https://github.com/catppuccin/tmux.git "$HOME/.config/tmux/plugins/catppuccin/tmux" \
        "$CATPPUCCIN_TMUX_VERSION"
    if $DRY_RUN; then dry "$HOME/.tmux/plugins/tpm/bin/install_plugins"; return; fi
    "$HOME/.tmux/plugins/tpm/bin/install_plugins" >/dev/null
    ok "TPM plugins installed"
}

install_nvim_plugins() {
    info "Neovim plugins (versions from lazy-lock.json)"
    if is_omarchy; then
        ok "Omarchy: its own nvim config manages the plugins, skipped"
        return
    fi
    # Mason starts installing LSPs/linters in the background and aborts when nvim
    # quits; harmless, it finishes them on the next normal start
    if $DRY_RUN; then dry "nvim --headless '+Lazy! restore' +qa"; return; fi
    local out status=0
    out="$(nvim --headless "+Lazy! restore" +qa 2>&1)" || status=$?
    grep -v -e '^\[mason.nvim\]' -e '^- ' -e '^Error in command line:' <<<"$out" || true
    (( status == 0 )) || die "nvim exited with status $status"
    ok "Neovim plugins installed"
    warn "Mason tools (LSPs, linters) install on the first nvim start; watch :Mason"
}

# -----------------------------------------------------------------------------
# 4. Login shell and services
# -----------------------------------------------------------------------------
# Prints the login shell of the current user
login_shell() {
    if is_macos; then
        dscl . -read "/Users/$USER" UserShell | sed 's/^UserShell: //'
    else
        getent passwd "$USER" | cut -d: -f7
    fi
}

set_login_shell() {
    info "Login shell"
    local zsh_path current
    current="$(login_shell || true)"
    # macOS uses /bin/zsh by default; keep it, or a zsh the user chose instead
    if is_macos && [[ "$current" == */zsh ]]; then
        ok "already $current"
        return
    fi
    zsh_path="$(command -v zsh || true)"
    if [[ -z "$zsh_path" ]]; then
        # Only possible in a dry run on a fresh system (zsh comes with the base packages)
        $DRY_RUN || die "zsh not found"
        dry "sudo chsh -s <zsh> $USER"
        return
    fi
    if [[ "$current" == "$zsh_path" ]]; then
        ok "already $zsh_path"
    else
        if ! grep -qx "$zsh_path" /etc/shells; then
            if $DRY_RUN; then dry "echo $zsh_path | sudo tee -a /etc/shells"
            else echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null; fi
        fi
        run sudo chsh -s "$zsh_path" "$USER"
        ok_done "changed to $zsh_path (takes effect in a new terminal)"
    fi
}

install_services() {
    info "WSL auto-update services"
    is_wsl || die "the auto-update services are meant for WSL only"
    [[ -d /run/systemd/system ]] || die "systemd is not running (/etc/wsl.conf: [boot] systemd=true)"

    local dir units
    case "$PKG" in
        apt)    dir=ubuntu;              units=(wsl-apt-update.service wsl-brew-update.service) ;;
        zypper) dir=openSUSE-Tumbleweed; units=(wsl-zypper-update.service wsl-brew-update.service) ;;
        *)      die "no services for this distribution" ;;
    esac

    for unit in "${units[@]}"; do
        # The brew unit has placeholders for the user name and home; fill in the current user
        if $DRY_RUN; then dry "install $dir/$unit to /etc/systemd/system/ (User=$USER)"; continue; fi
        sed -e "s|^User=.*|User=$USER|" -e "s|^Environment=HOME=.*|Environment=HOME=$HOME|" \
            "$DOTFILES/systemd-services/$dir/$unit" | sudo tee "/etc/systemd/system/$unit" >/dev/null
    done
    run sudo systemctl daemon-reload
    run sudo systemctl enable "${units[@]}"
    ok_done "enabled ${units[*]}"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
[[ $EUID -ne 0 ]] || die "run as your normal user, not root (sudo is used where needed)"
if $DRY_RUN; then info "Dry run: nothing will be changed"; fi

if $LINKS_ONLY; then
    install_links
    install_wezterm
    if $DRY_RUN; then info "Dry run finished, nothing was changed."; fi
    exit 0
fi

PKG="$(pkg_manager)"   # exits here on unsupported distributions

install_base_packages
install_wezterm_package
install_brew
install_claude
install_links
install_wezterm
install_tmux_plugins
install_nvim_plugins
set_login_shell
$WITH_SERVICES && install_services

if $DRY_RUN; then
    info "Dry run finished, nothing was changed."
else
    if is_macos; then
        info "To use docker or kind, open OrbStack once and finish its setup: open -a OrbStack"
    fi
    info "Done. Open a new terminal (or run: exec zsh)."
fi
