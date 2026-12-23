#!/usr/bin/env bash
# Checks the packages Nirvana Shell depends on against Arch's package
# databases and the AUR, for CI. Read-only: it changes nothing, and it
# expects synced databases (`pacman -Syu` first, in a disposable container).
#
#     .github/scripts/check-packages.sh [path/to/install.sh]
#
# Required: every package quickshell/install.sh installs with pacman must be
# in an official repository (core or extra). One that is only in the AUR, or
# nowhere, fails, since pacman can't install it.
#
# Optional AUR: the AUR packages the shell uses when present (listed below)
# must be in the AUR and not in an official repository; one that became
# official fails too, so it gets reclassified rather than missed.
#
# It fails closed: install.sh must name its packages only in the ways listed
# below (KNOWN_LISTS, ALSO and the one pacman command), and anything else
# there that could add a package stops the check rather than going unchecked.
#
# Limits. This reads install.sh as text, line by line; it is not a Bash
# parser, on purpose. It looks for the forms of package tool, option and
# list it knows, so it doesn't see packages installed:
#   - through indirection: a variable or alias for the tool or its options
#     ("$PM" -S), eval, a wrapper function, a command built in a string;
#   - by commands spread over lines with \ continuations, or in heredocs;
#   - by any file other than install.sh: files it sources or runs, the
#     scripts under quickshell/scripts, the standalone packages under
#     packaging/, and pip, go or curl downloads (none of which pacman does);
#   - as commands the shell runs without installing them (a runtime
#     dependency missing from the lists is not noticed).
# Meanwhile a harmless line naming a package tool with an install option
# (an echo telling you to run pacman -Syu, say) stops the check: update the
# check, or reword the line. A shared dependency manifest, read by both
# install.sh and this check, is planned for Patch E and replaces most of this.
#
# Exits 0 if all are found where they should be, 1 if some aren't, and 2 if
# it couldn't check: no pacman, empty or unreadable databases, the AUR not
# answering or answering inconsistently, or install.sh no longer laid out as
# expected. A failed check is never reported as packages missing, nor as all
# found. Its tests, with mock pacman and AUR answers:
# .github/scripts/check-packages.test.sh
set -uo pipefail

INSTALLER=${1:-quickshell/install.sh}
# The package lists in install.sh, and what it adds besides them.
KNOWN_LISTS=(PACMAN_PKGS HYPR_PKGS NIRI_PKGS EXTRA_PKGS)
ALSO=(quickshell) # pkgs+=(quickshell), unless qs is installed already
# The one command in install.sh that installs packages.
INSTALL_CMD='sudo pacman -S --needed "${pkgs[@]}"'
# Optional AUR packages, and where they are used.
OPTIONAL_AUR=(
    yay                               # scripts/system-upgrade: AUR checks and upgrades
    paru                              # scripts/system-upgrade: the same
    quickshell-git                    # install.sh: kept instead of quickshell if installed
    ttf-material-symbols-variable-git # install.sh: used instead of the fetched icon font
)
AUR_RPC=${AUR_RPC:-https://aur.archlinux.org/rpc/v5/info}

cant() { echo "couldn't check: $*" >&2; exit 2; }
trim() { local x=$1; x=${x#"${x%%[![:space:]]*}"}; printf '%s' "${x%"${x##*[![:space:]]}"}"; }
is_known_list() { local l; for l in "${KNOWN_LISTS[@]}"; do [[ $1 == "$l" ]] && return 0; done; return 1; }
is_also() { local a; for a in "${ALSO[@]}"; do [[ $1 == "$a" ]] && return 0; done; return 1; }

T=$(mktemp -d) || cant "no temporary folder"
trap 'rm -rf -- "$T"' EXIT

[[ -r $INSTALLER ]] || cant "$INSTALLER not found"
for c in pacman curl jq awk; do
    command -v "$c" >/dev/null || cant "$c is not installed"
done
printf 'x\n' | grep -qP '(?<!y)x' 2>/dev/null || cant "grep can't match Perl-style patterns (grep -P)"

# ── What install.sh installs ─────────────────────────────────────────────────

# install.sh's lines, without comment lines.
grep -nvE '^[[:space:]]*#' "$INSTALLER" >"$T/code"

# The words of NAME=( ... ), comments left out.
extract() {
    awk -v n="$1" '
        !on && index($0, n "=(") == 1 { on = 1; $0 = substr($0, length(n) + 3) }
        on {
            sub(/#.*/, "")
            if (index($0, ")")) { print substr($0, 1, index($0, ")") - 1); exit }
            print
        }' "$INSTALLER" | tr -s ' \t' '\n\n' | sed '/^$/d'
}

# Every package list must be a known one, and each known one defined once.
grep -oE '(^|[^A-Za-z0-9_])[A-Za-z0-9_]*_PKGS\+?=\(' "$T/code" |
    sed -E 's/^[^A-Za-z0-9_]//; s/\+?=\($//' >"$T/lists"
while IFS= read -r l; do
    is_known_list "$l" || cant "install.sh has a package list this check doesn't know: $l (add it to KNOWN_LISTS)"
done <"$T/lists"
for l in "${KNOWN_LISTS[@]}"; do
    [[ $(grep -cxF -- "$l" "$T/lists") == 1 ]] || cant "install.sh should define $l=( ... ) exactly once: update this check to match it"
done

# Each known list is used only in its definition and whole, as "${NAME[@]}":
# no NAME[i]=, NAME+=, unset, mapfile, read -a, or anything else.
for l in "${KNOWN_LISTS[@]}"; do
    all=$(grep -oP "(?<![A-Za-z0-9_])$l(?![A-Za-z0-9_])" "$T/code" | wc -l)
    whole=$(grep -oF "\"\${$l[@]}\"" "$T/code" | wc -l)
    [[ $all == $((1 + whole)) ]] ||
        cant "install.sh changes or uses $l in a way this check can't follow: $(grep -P "(?<![A-Za-z0-9_])$l(?![A-Za-z0-9_])" "$T/code" | grep -vE "^[0-9]+:$l=\(" | grep -vF "\"\${$l[@]}\"" | head -n 1 | cut -d: -f2- | sed 's/^[[:space:]]*//')"
done

# install_packages(), the function that installs them, without comment lines.
awk '/^install_packages\(\) *\{/ { on = 1 } on { print FNR ":" $0 } on && /^\}/ { exit }' "$INSTALLER" |
    grep -vE '^[0-9]+:[[:space:]]*#' >"$T/func"
[[ -s $T/func ]] && tail -n 1 "$T/func" | grep -qE '^[0-9]+:\}' ||
    cant "install.sh has no install_packages() function as expected: update this check"

# Exactly one line in all of install.sh installs packages: install_packages()'s,
# which must be INSTALL_CMD exactly, with nothing before or after it. An
# installing line is one naming a package tool (pacman, an AUR helper,
# makepkg) with an install option anywhere on it (-S…, -U…, --sync,
# --upgrade), in any order.
TOOL='(^|[^A-Za-z0-9_-])(pacman|yay|paru|pamac|trizen|pikaur|aura|makepkg)([^A-Za-z0-9_-]|$)'
OPTION='(^|[[:space:]"'"'"'=])(-[A-Za-z]*[SU][A-Za-z]*|--sync|--upgrade)([[:space:]"'"'"';)]|$)'
grep -E "$TOOL" "$T/code" | grep -E "$OPTION" >"$T/installs"
grep -E '(^|[^A-Za-z0-9_-])makepkg([^A-Za-z0-9_-]|$)' "$T/code" >>"$T/installs"
sort -u -o "$T/installs" "$T/installs"
[[ $(wc -l <"$T/installs") == 1 && $(trim "$(cut -d: -f2- "$T/installs")") == "$INSTALL_CMD" ]] &&
    grep -qxF -- "$(cat "$T/installs")" "$T/func" ||
    cant "install.sh should install packages with exactly one command, $INSTALL_CMD; found: $(cut -d: -f2- "$T/installs" | sed 's/^[[:space:]]*//' | paste -sd '|')"

# In it, every addition to pkgs must be a known list or one of ALSO, on one
# line, and pkgs must be used in no other way (no pkgs[i]=, read -a, mapfile, …).
PKGS_WORD='(^|[^A-Za-z0-9_])pkgs([^A-Za-z0-9_]|$)'
ADD='(^|[^A-Za-z0-9_])pkgs\+?=\('
: >"$T/also-seen"
adds=0
while IFS= read -r line; do
    code=${line#*:}
    trimmed=$(trim "$code")
    [[ $trimmed == "$INSTALL_CMD" ]] && continue
    [[ $code =~ $ADD ]] || cant "install.sh uses pkgs in a way this check can't follow: $code"
    [[ $(grep -oE "$ADD" <<<"$code" | wc -l) == 1 ]] || cant "more than one addition to pkgs on a line, which this check can't read: $code"
    body=${code#*"${BASH_REMATCH[0]}"}
    [[ $body == *')'* ]] || cant "an addition to pkgs spans lines, which this check can't read: $code"
    rest=${body#*)}
    body=${body%%)*}
    [[ $rest =~ $PKGS_WORD ]] && cant "install.sh uses pkgs in a way this check can't follow: $code"
    read -ra words <<<"$body"
    ((${#words[@]})) || cant "an empty addition to pkgs: $code"
    for w in "${words[@]}"; do
        if [[ $w =~ ^\"\$\{([A-Za-z0-9_]+)\[@\]\}\"$ ]] && is_known_list "${BASH_REMATCH[1]}"; then
            continue
        elif is_also "$w"; then
            echo "$w" >>"$T/also-seen"
        else
            cant "install.sh adds a package this check doesn't know about: $w (in: $code)"
        fi
    done
    adds=$((adds + 1))
done < <(grep -E "$PKGS_WORD" "$T/func")
((adds)) || cant "install.sh no longer builds its pkgs list: update this check"
for a in "${ALSO[@]}"; do
    grep -qxF -- "$a" "$T/also-seen" || cant "install.sh no longer adds $a as expected: update this check"
done

: >"$T/required"
for l in "${KNOWN_LISTS[@]}"; do
    words=$(extract "$l")
    [[ -n $words ]] || cant "the $l list in install.sh is empty"
    printf '%s\n' "$words" >>"$T/required"
done
printf '%s\n' "${ALSO[@]}" >>"$T/required"
sort -u -o "$T/required" "$T/required"
printf '%s\n' "${OPTIONAL_AUR[@]}" | sort -u >"$T/optional"
grep -vE '^[a-z0-9@_+][a-z0-9@._+-]*$' "$T/required" "$T/optional" && cant "the lists above hold something that isn't a package name"
sort -u "$T/required" "$T/optional" >"$T/queried"

# ── The official databases ───────────────────────────────────────────────────
# They must be there and hold what they always do.
for r in core extra; do
    pacman -Slq "$r" >"$T/$r" 2>"$T/err" || cant "pacman can't read the $r database: $(head -c 300 "$T/err")"
done
grep -qx pacman "$T/core" || cant "the core database is empty or incomplete: sync it with pacman -Syu"
[[ $(wc -l <"$T/extra") -ge 1000 ]] || cant "the extra database is empty or incomplete: sync it with pacman -Syu"
sort -u "$T/core" "$T/extra" >"$T/official"

# ── The AUR ──────────────────────────────────────────────────────────────────
# One query for everything, so the AUR-only required packages are named too.
# The answer must be whole and consistent; a package absent from such an
# answer is one the AUR doesn't have.
query=()
while IFS= read -r p; do query+=(--data-urlencode "arg[]=$p"); done <"$T/queried"
curl -fsS --retry 3 --retry-delay 5 --max-time 60 -G "$AUR_RPC" "${query[@]}" >"$T/aur.json" 2>"$T/err" ||
    cant "the AUR didn't answer: $(head -c 300 "$T/err")"
odd() { cant "the AUR's answer $1: $(head -c 300 "$T/aur.json")"; }
jq -e . "$T/aur.json" >/dev/null 2>&1 || odd "isn't JSON"
jq -e 'type == "object" and (has("error") | not)' "$T/aur.json" >/dev/null || odd "is an error"
jq -e '.version == 5 and .type == "multiinfo"' "$T/aur.json" >/dev/null || odd "isn't a version 5 multiinfo answer"
jq -e '(.results | type) == "array" and (.resultcount | type) == "number" and .resultcount == (.results | length)' "$T/aur.json" >/dev/null ||
    odd "has a result count that doesn't match its results"
jq -e 'all(.results[]; type == "object" and (.Name | type) == "string" and .Name != "")' "$T/aur.json" >/dev/null ||
    odd "has results without a package name"
# \A and \z, since jq's $ also matches before a final newline.
jq -e 'all(.results[]; .Name | test("\\A[a-z0-9@_+][a-z0-9@._+-]*\\z"))' "$T/aur.json" >/dev/null ||
    odd "has a result whose name isn't a package name"
jq -r '.results[].Name' "$T/aur.json" >"$T/aur-all"
sort -u "$T/aur-all" >"$T/aur"
[[ $(wc -l <"$T/aur-all") == $(wc -l <"$T/aur") ]] || odd "names a package more than once"
unasked=$(comm -23 "$T/aur" "$T/queried" | paste -sd ' ')
[[ -z $unasked ]] || odd "names packages that weren't asked for ($unasked)"

# ── Results ──────────────────────────────────────────────────────────────────

in_list() { grep -qxF -- "$1" "$2"; }
bad=0

echo "## Required: official repositories"
while IFS= read -r p; do
    if in_list "$p" "$T/core"; then
        echo "ok   $p (core)"
    elif in_list "$p" "$T/extra"; then
        echo "ok   $p (extra)"
    elif by=$(pacman -Sddp --print-format '%r/%n' -- "$p" 2>/dev/null) && [[ $by =~ ^(core|extra)/[^[:space:]]+$ ]]; then
        echo "ok   $p (provided by $by)"
    elif in_list "$p" "$T/aur"; then
        echo "FAIL $p is only in the AUR: pacman can't install it"
        bad=1
    else
        echo "FAIL $p is in neither the official repositories nor the AUR"
        bad=1
    fi
done <"$T/required"

echo "## Optional: AUR"
while IFS= read -r p; do
    if in_list "$p" "$T/official"; then
        echo "FAIL $p is now in an official repository: reclassify it"
        bad=1
    elif in_list "$p" "$T/aur"; then
        info=$(jq -r --arg p "$p" '.results[] | select(.Name == $p) |
            [if .Maintainer == null then "orphaned" else empty end,
             if .OutOfDate != null then "flagged out of date" else empty end] | join(", ")' "$T/aur.json")
        echo "ok   $p (AUR${info:+; $info})"
    else
        echo "FAIL $p is not in the AUR"
        bad=1
    fi
done <"$T/optional"

if ((bad)); then echo "Some packages aren't where they should be (above)."; else echo "All packages found where they should be."; fi
exit "$bad"
