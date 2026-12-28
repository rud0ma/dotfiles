#!/usr/bin/env bash
# Open a URL or file from WSL with Windows (default browser / default app).
#
# Used as $BROWSER under WSL (see zsh/.zshrc): tools such as `az login` or
# `gh auth login` would otherwise pick WSLg's gio, which has no browser to open
# URLs with. Also on the PATH as `xdg-open` (scripts/wsl-bin/) for tools that
# ignore $BROWSER, e.g. `jf login`, yazi or lazygit.
#
# The target is handed to PowerShell via WSLENV instead of the command line, so
# Windows never parses the & and % characters in it. Existing Linux paths are
# converted to Windows paths (\\wsl.localhost\...) with wslpath.

set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: ${0##*/} <url-or-file>" >&2
    exit 2
fi

target="$1"
if [[ -e "$target" ]]; then
    target="$(wslpath -w "$target")"
fi

# shellcheck disable=SC2016  # $env:URL is PowerShell syntax, not a shell variable
URL="$target" WSLENV="URL${WSLENV:+:$WSLENV}" \
    exec powershell.exe -NoProfile -NonInteractive -Command 'Start-Process $env:URL'
