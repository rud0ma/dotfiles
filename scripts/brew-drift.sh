#!/usr/bin/env bash
# Compare the installed Homebrew packages with the Brewfile, because
# `brew bundle dump` fails on WSL (WinGet integration).
#
#   + installed, but not in the Brewfile  -> add it to the Brewfile or uninstall it
#   - in the Brewfile, but not installed  -> run: brew bundle --file=Brewfile
#
# Exits 1 if there is any difference.

set -euo pipefail

BREWFILE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/Brewfile"

# Strip the tap prefix (derailed/k9s/k9s -> k9s) and sort
names() { sed 's|.*/||' | sort -u; }

drift=0
# compare <label> <wanted> <installed on request> <installed at all>
compare() {
    local label="$1" wanted="$2" requested="$3" installed="$4" extra missing
    extra="$(comm -13 <(echo "$wanted") <(echo "$requested") | sed '/^$/d')"
    missing="$(comm -23 <(echo "$wanted") <(echo "$installed") | sed '/^$/d')"
    if [[ -n "$extra" ]]; then
        drift=1
        echo "$label installed, but not in the Brewfile:"
        # shellcheck disable=SC2001  # sed prefixes every line
        sed 's/^/  + /' <<<"$extra"
    fi
    if [[ -n "$missing" ]]; then
        drift=1
        echo "$label in the Brewfile, but not installed:"
        # shellcheck disable=SC2001
        sed 's/^/  - /' <<<"$missing"
    fi
}

# Formulae: only those installed on request count as "extra" (dependencies are
# fine), but any installed formula satisfies a Brewfile entry
compare "Formulae" \
    "$(brew bundle list --file="$BREWFILE" --formula | names)" \
    "$(brew list --formula --installed-on-request | names)" \
    "$(brew list --formula | names)"

casks="$(brew list --cask | names)"
compare "Casks" "$(brew bundle list --file="$BREWFILE" --cask | names)" "$casks" "$casks"

taps="$(brew tap | sort -u)"
compare "Taps" "$(brew bundle list --file="$BREWFILE" --tap | sort -u)" "$taps" "$taps"

if (( drift == 0 )); then
    echo "Brewfile and installed packages match."
fi
exit "$drift"
