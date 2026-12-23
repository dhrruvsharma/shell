#!/usr/bin/env bash
# Whitespace and shell syntax checks, for CI and for running by hand.
#
#     .github/scripts/lint.sh [BASE]
#
# Whitespace: `git diff --check` on what changed since BASE (a commit), or,
# without BASE, on your uncommitted changes. Some files predate this check
# and have trailing whitespace, so only changes are held to it.
#
# Syntax: every tracked shell script (a bash or sh #! line, or a .sh name)
# is parsed with `bash -n` or `sh -n`. Nothing is run.
#
# Exits 0 if all is clean, 1 if a check found problems, 2 if it couldn't
# check (not a git checkout, or BASE isn't a commit).
set -uo pipefail

root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "lint: not inside a git checkout" >&2; exit 2; }
cd "$root" || exit 2
bad=0

if (($#)); then
    git rev-parse --verify -q "$1^{commit}" >/dev/null || { echo "lint: $1 is not a commit" >&2; exit 2; }
    echo "## Whitespace in changes since $(git rev-parse --short "$1")"
    range=("$1" HEAD)
else
    echo "## Whitespace in uncommitted changes"
    range=(HEAD)
fi
if out=$(git -c core.whitespace=trailing-space,space-before-tab diff --check "${range[@]}" --); then
    echo "ok"
else
    printf '%s\n' "$out"
    bad=1
fi

echo "## Shell syntax"
count=0 synbad=0
while IFS= read -r -d '' f; do
    [[ -f $f && ! -L $f ]] || continue
    # Only a #! line is read, so binary files (images, fonts) are skipped.
    first=
    if [[ $(head -c 2 -- "$f" 2>/dev/null | tr -d '\0') == '#!' ]]; then
        first=$(head -n 1 -- "$f" | head -c 200 | tr -d '\0')
    fi
    case $first in
        '#!'*bash*) sh=bash ;;
        '#!'*/sh | '#!'*/sh\ * | '#!'*'env sh'*) sh=sh ;;
        *) [[ $f == *.sh ]] && sh=bash || continue ;;
    esac
    count=$((count + 1))
    if ! err=$("$sh" -n -- "$f" 2>&1); then
        echo "FAIL $f ($sh -n)"
        printf '%s\n' "$err" | sed 's/^/     /'
        synbad=1
    fi
done < <(git ls-files -z)
((count)) || { echo "lint: found no shell scripts to check" >&2; exit 2; }
((synbad)) || echo "ok ($count scripts)"
exit $((bad || synbad))
