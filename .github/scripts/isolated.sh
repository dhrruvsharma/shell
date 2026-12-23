#!/usr/bin/env bash
# Runs a command in a PID namespace of its own, with its own /proc, for CI:
# the tests in it see and can signal only their own processes.
#
#     sudo .github/scripts/isolated.sh [--user NAME] -- COMMAND [ARG...]
#     sudo .github/scripts/isolated.sh --check
#
# Needs root, as on CI's disposable runners, and changes no host setting: no
# sysctl, no AppArmor profile, nothing that outlives the command. The
# namespace, its /proc mount and every process in it end with COMMAND, or
# with this script if it is stopped. --user runs COMMAND as that user (its
# own groups; switching away from root drops all capabilities).
#
# PID 1 in the namespace is a bash that starts COMMAND, then only waits, so
# processes the tests leave behind are reaped rather than kept as zombies.
# COMMAND gets the default action for every signal, and the stdin this
# script was given, as if it had been started directly.
#
# Exits with COMMAND's status, 2 if used wrongly, or 3 if no PID namespace
# can be made here. --check only says which: 0 if one can be made, else 3,
# so the caller can decide beforehand whether to go on without one.
set -u

[[ $EUID -eq 0 ]] || { echo "isolated.sh: needs root (run it with sudo)" >&2; exit 2; }
NS=(unshare --pid --fork --mount-proc --kill-child)
can() { "${NS[@]}" true 2>/dev/null || { echo "isolated.sh: can't make a PID namespace here" >&2; return 3; }; }
if [[ ${1-} == --check ]]; then
    (($# == 1)) || { echo "isolated.sh: --check takes nothing else" >&2; exit 2; }
    can
    exit
fi
drop=()
if [[ ${1-} == --user ]]; then
    [[ -n ${2-} ]] && id -u -- "$2" >/dev/null 2>&1 || { echo "isolated.sh: no user ${2-}" >&2; exit 2; }
    drop=(setpriv --reuid="$(id -u -- "$2")" --regid="$(id -g -- "$2")" --init-groups)
    shift 2
fi
[[ ${1-} == -- ]] && shift
(($#)) || { echo "isolated.sh: no command given" >&2; exit 2; }

can || exit

# shellcheck disable=SC2016 # expanded by the namespace's bash
exec "${NS[@]}" bash -c 'env --default-signal "$@" <&0 & wait "$!"' isolated "${drop[@]}" "$@"
