# =============================================================================
# PATH & Homebrew
# =============================================================================
# Homebrew must come first: it sets PATH and FPATH (needed by compinit below)
if [[ $OSTYPE == darwin* ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv zsh)"
else
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
fi

# _cached_init <name> <command...>: source the output of a tool's init command
# (e.g. `starship init zsh`) from a cache instead of running it on every start.
# The cache file name contains the resolved binary path, which changes with
# every brew upgrade or reinstall, so a new version regenerates the cache.
_cached_init() {
    local name=$1 bin=${commands[$2]:-$2}
    local dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
    local cache=$dir/init-$name-${${bin:A}//\//%}.zsh
    if [[ ! -s $cache ]]; then
        mkdir -p $dir
        rm -f $cache $dir/init-$name-*(N)
        "${@:2}" >| $cache || { rm -f $cache; return 1; }
    fi
    source $cache
}

typeset -U path                      # keep $path free of duplicates
path=("$HOME/.local/bin" $path)
path+=(/usr/local/go/bin(N))         # (N): only added if the directory exists

# =============================================================================
# Environment
# =============================================================================
export EDITOR=nvim
export GOPATH="$HOME/go"
# kind uses docker by default; on macOS OrbStack provides it, on Linux use podman
[[ $OSTYPE == darwin* ]] || export KIND_EXPERIMENTAL_PROVIDER=podman

# Preview only for Ctrl+T (files and directories). Not in FZF_DEFAULT_OPTS: that also
# applies to Ctrl+R, Alt+C and zi, whose entries are not files.
export FZF_CTRL_T_OPTS="--preview '[ -d {} ] && ls -A {} || bat --color=always --style=numbers --line-range=:500 {}'"

# WSL: open URLs (az login, gh auth login, ...) in the Windows default browser;
# otherwise tools pick WSLg's gio, which has no browser to open them with.
# ${(%):-%x}:A is this file with symlinks resolved, i.e. <repo>/zsh/.zshrc.
if [[ -n $WSL_DISTRO_NAME ]]; then
    export BROWSER=${${(%):-%x}:A:h:h}/scripts/wsl-open-url.sh
    # The same as xdg-open, for tools that ignore $BROWSER (jf login, yazi,
    # lazygit); first in PATH so a later installed xdg-utils doesn't win
    path=(${BROWSER:h}/wsl-bin $path)
fi

# =============================================================================
# History
# =============================================================================
HISTFILE=~/.histfile
HISTSIZE=50000             # entries kept in memory
SAVEHIST=50000             # entries written to $HISTFILE

#setopt appendhistory      # redundant: implied by sharehistory
#setopt incappendhistory   # redundant: sharehistory already writes immediately (don't combine both)
setopt sharehistory        # write immediately and share history between sessions
setopt extendedhistory     # store timestamp and duration per entry
#setopt histignoredups     # redundant: covered by histignorealldups
setopt histignorealldups   # drop older duplicates of a command
setopt histsavenodups      # don't write duplicates to $HISTFILE
setopt histverify          # show expanded !-history before executing
setopt histnostore         # don't store the `history` command itself

# =============================================================================
# Shell options
# =============================================================================
setopt nobeep nohistbeep nolistbeep   # silence all bells
setopt longlistjobs        # list jobs in long format
setopt printexitvalue      # print non-zero exit codes
setopt noclobber           # `>` won't overwrite existing files (use `>|`)
setopt interactivecomments # allow `# comments` on the command line
unsetopt hup               # don't kill background jobs when the shell exits

# =============================================================================
# Completion
# =============================================================================
autoload -Uz compinit
# Full check and rebuild of ~/.zcompdump at most once a day, otherwise load the
# dump directly (saves ~150 ms per start). New completions after `brew install`
# show up within a day, or immediately after `rm ~/.zcompdump`.
_zcompdump=(${ZDOTDIR:-$HOME}/.zcompdump(N.mh-24))
if (( $#_zcompdump )); then compinit -C; else compinit; fi
unset _zcompdump
autoload -U zmv            # batch rename, e.g. zmv '(*).txt' '$1.md'

zstyle ':completion:*' menu select                    # arrow-key menu
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'   # case-insensitive matching
# (list-colors is set below, once LS_COLORS is known)

# =============================================================================
# Key bindings
# =============================================================================
bindkey -v                 # vi keymap
KEYTIMEOUT=1               # switch to vi normal mode on Esc without delay

# Emacs-style line navigation (also works in vi insert mode)
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line

# Ctrl+Left / Ctrl+Right: move by word
bindkey "\e[1;5C" forward-word
bindkey "\e[1;5D" backward-word
bindkey "\eOc" forward-word        # urxvt
bindkey "\eOd" backward-word       # urxvt
bindkey "\e[1;3C" forward-word     # Alt/Option (macOS uses Ctrl+arrows for spaces)
bindkey "\e[1;3D" backward-word

# Ctrl+Delete: delete next word
bindkey "\e[3;5~" kill-word
bindkey "\e[3^" kill-word          # urxvt

# Ctrl+Backspace: delete previous word
bindkey '^H' backward-kill-word

# Ctrl+Shift+Delete: delete to end of line
bindkey "\e[3;6~" kill-line
bindkey "\e[3@" kill-line          # urxvt

# =============================================================================
# Colors & aliases
# =============================================================================
# Load LS_COLORS: ~/.dircolors > /etc/DIR_COLORS > built-in defaults
if (( $+commands[dircolors] )); then
    if [[ -r ~/.dircolors ]]; then
        eval "$(dircolors -b ~/.dircolors)"
    elif [[ -r /etc/DIR_COLORS ]]; then
        eval "$(dircolors -b /etc/DIR_COLORS)"
    else
        eval "$(dircolors -b)"
    fi
    zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
else
    zstyle ':completion:*' list-colors ''   # macOS has no dircolors: zsh's default colors
fi

alias ls='ls --color=auto'
alias ll='ls -lah'
alias grep='grep --color=auto'
alias aqua='asciiquarium'
alias sl='sl | lolcat'

# =============================================================================
# Functions
# =============================================================================
# Pick file(s) with fzf (bat preview) and open them in nvim; no-op if aborted
function inv {
    local -a files
    files=("${(@f)$(fzf -m --preview='bat --color=always {}')}") || return
    [[ -n ${files[1]} ]] && nvim -- "${files[@]}"
}

# yazi wrapper: cd into the directory yazi was in when it exited
function yy {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
        builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
}

# =============================================================================
# Tool integrations
# =============================================================================
_cached_init starship starship init zsh   # prompt
_cached_init fzf fzf --zsh                # key bindings (Ctrl+R, Ctrl+T, Alt+C) & completion

# Optional plugins (brew install zsh-autosuggestions zsh-syntax-highlighting);
# syntax-highlighting must be sourced after all other widgets are defined
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    [[ -r $HOMEBREW_PREFIX/share/$plugin/$plugin.zsh ]] && source "$HOMEBREW_PREFIX/share/$plugin/$plugin.zsh"
done
unset plugin

# Omarchy: reuse the aliases and functions it ships for bash, so they stay up
# to date with Omarchy. Loaded in sh emulation because they are written for bash.
# Override single entries in ~/.zshrc.local (e.g. `unalias cd`).
for f in ~/.local/share/omarchy/default/bash/{aliases,functions}(N); do
    emulate sh -c "source ${(q)f}"
done
unset f

# Machine-local settings (not in the repo: secrets, company hosts, ...).
# See zsh/.zshrc.local.example
[[ -r ~/.zshrc.local ]] && source ~/.zshrc.local

_cached_init zoxide zoxide init zsh      # smarter cd (`z`); keep this last
