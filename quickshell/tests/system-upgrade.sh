#!/usr/bin/env bash
# Tests for scripts/system-upgrade, with mock package managers, terminals and
# systemd: nothing real is checked, installed or upgraded, nothing outside a
# temporary folder is changed, and only processes these tests started are
# ever signalled. Exits nonzero if any check fails.
#
#     tests/system-upgrade.sh
#
# Run as yourself (on Omarchy too: its detection is pointed at the test's own
# folders). Run as root, everything runs as `nobody` instead, as for an
# ordinary user, and two checks that need root are added. Root runs are for
# disposable machines (CI's runners and containers) only, so they refuse to
# start unless NIRVANA_ALLOW_ROOT_TESTS=1 says this is one.
set -u
if [[ $EUID -eq 0 && ${NIRVANA_ALLOW_ROOT_TESTS-} != 1 ]]; then
    echo "Not running as root here: run these tests as yourself. Root runs are for" >&2
    echo "disposable CI machines, with NIRVANA_ALLOW_ROOT_TESTS=1." >&2
    exit 2
fi
S=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/scripts/system-upgrade
W=$(mktemp -d)
chmod 755 "$W"
n=0 bad=0 CASE=0
PIDS=$W/pids
: >"$PIDS"
chmod 666 "$PIDS"

# Only what the tests started, by the PIDs they wrote down.
cleanup() {
    local p
    while read -r p; do
        [[ $p =~ ^[0-9]+$ ]] && kill -KILL "$p" 2>/dev/null
    done <"$PIDS"
    rm -rf -- "$W"
}
trap cleanup EXIT

ok() {
    n=$((n + 1))
    if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi
}

if [[ $EUID -eq 0 ]]; then NB=65534 AS=(setpriv --reuid=65534 --regid=65534 --clear-groups); else NB=$EUID AS=(); fi
own() { if [[ $EUID -eq 0 ]]; then chown "$@"; fi; }
root_only() { [[ $EUID -eq 0 ]] || { echo "skip $1 (needs root)"; return 1; }; }

BASE=$W/base
mkdir "$BASE"
for c in bash sh env timeout mktemp grep flock getent id cut readlink setsid head cat printf sleep sed tr touch chmod mkdir kill ls basename date stat xargs mv od; do
    ln -s "$(type -P "$c")" "$BASE/$c"
done
ln -s /usr/bin/rm "$BASE/rm"

new() {
    C=$W/c$((++CASE)) M=$C/bin H=$C/home RT=$C/rt
    mkdir -p "$M" "$H" "$RT"
    LOG=$C/log
    : >"$LOG"
    chmod 666 "$LOG"
    own -R "$NB" "$H" "$RT"
    chmod 700 "$RT"
    chmod 777 "$C"
    chmod 755 "$M"
    unset TERMINAL
    KEY=y
}
# A mock command: logs how it was called, then runs the body. "track" in a
# body writes down its PID, for cleanup and for the tests to signal.
mock() {
    printf '#!/usr/bin/env bash\ntrack() { echo $$ >>"%s"; }\nprintf "%%s\\n" "$(basename "$0")$(printf " %%s" "$@")" >>"$LOG"\n%s\n' "$PIDS" "${2-}" >"$M/$1"
    chmod 755 "$M/$1"
}
# Everything as an ordinary user, with Omarchy looked for only here.
U() {
    "${AS[@]}" env -i PATH="$M:$BASE" HOME="$H" LOG="$LOG" ${RT:+XDG_RUNTIME_DIR="$RT"} \
        NIRVANA_OMARCHY_DIRS="$C/omarchy:$H/.local/share/omarchy" NIRVANA_CHECK_TIMEOUT="${TO:-5}" \
        ${TERMINAL+TERMINAL="$TERMINAL"} "$@"
}
st() { U "$S" status; }
# A terminal that runs the command line it's given, writes down that
# command's PID (in $C/run), and answers its questions with $KEY.
term() {
    mock kitty "echo \$\$ >\"$C/run\"; track; while [[ \$1 != -e ]]; do shift; done; shift; exec \"\$@\" <<<\"$KEY\" >>\"\$LOG.out\" 2>&1"
}
slowterm() {
    mock kitty "sleep $1; echo \$\$ >\"$C/run\"; track; while [[ \$1 != -e ]]; do shift; done; shift; exec \"\$@\" <<<\"$KEY\" >>\"\$LOG.out\" 2>&1"
}
# (a zombie, killed but not yet reaped, doesn't count)
alive() { local s; s=$(cat "/proc/$1/stat" 2>/dev/null) || return 1; s=${s##*) }; [[ ${s%% *} != Z ]]; }
# Waits up to $2 seconds (default 3) for status to be $1.
until_st() {
    local i
    for ((i = 0; i < ${2:-5} * 10; i++)); do
        [[ $(st) == "$1" ]] && return 0
        sleep .1
    done
    return 1
}
# Waits up to 5 seconds for a line matching $1 in file $2.
until_in() {
    local i
    for ((i = 0; i < 50; i++)); do
        grep -q -- "$1" "$2" 2>/dev/null && return 0
        sleep .1
    done
    return 1
}
token_files() { ls "$RT/nirvana-upgrade/" 2>/dev/null | grep -cE '^(launch|claimed)\.'; }

echo "## AUR and repository checks: only a clear answer counts"
new
mock yay 'echo "failed to contact AUR" >&2; exit 1'
ok "exit 1 + 'failed to contact AUR': failed, with the message" '[[ "$(U $S check-aur)" == $'"'"'@@status failed\n@@error failed to contact AUR'"'"' ]]'
mock yay 'echo "foo 1 -> 2"; echo "error: failed to contact AUR" >&2; exit 0'
ok "exit 0 with updates and an error on stderr: failed" 'U $S check-aur | grep -qx "@@status failed"'
mock yay 'echo "foo 1 -> 2"; echo "garbage line"; exit 0'
ok "a malformed line among updates: failed, says which" 'R=$(U $S check-aur); [[ $R == *"@@status failed"* && $R == *"unexpected output: garbage line"* ]]'
mock yay 'echo "Nothing to do"; exit 1'
ok "exit 1 with words but no updates: failed, not none" 'U $S check-aur | grep -qx "@@status failed"'
mock yay 'echo " -> Missing AUR Packages: x" >&2; exit 1'
ok "stderr with no updates: failed" 'U $S check-aur | grep -qx "@@status failed"'
mock yay 'exit 1'
ok "exit 1, silent: none" '[[ "$(U $S check-aur)" == "@@status none" ]]'
mock yay 'echo "foo 1 -> 2"; echo "bar 3 -> 4 [ignored]"'
ok "updates (paru's [ignored] too): ok" '[[ "$(U $S check-aur)" == $'"'"'foo 1 -> 2\nbar 3 -> 4 [ignored]\n@@status ok'"'"' ]]'
mock checkupdates 'echo "linux 1 -> 2"; echo "warning: something" >&2; exit 0'
ok "checkupdates exit 0 with stderr: failed" 'U $S check-repo | grep -qx "@@status failed"'
mock checkupdates 'exit 2'
ok "checkupdates exit 2, silent: none" '[[ "$(U $S check-repo)" == "@@status none" ]]'
mock checkupdates 'echo "==> ERROR: Cannot fetch updates" >&2; exit 1'
ok "checkupdates failing: failed" 'U $S check-repo | grep -qx "@@status failed"'

echo "## timeouts hold, even against SIGTERM"
new
mock checkupdates 'track; trap "" TERM; sleep 60 & echo $! >>"'"$PIDS"'"; wait'
T0=$(date +%s); R=$(TO=1 U "$S" check-repo); T1=$(date +%s)
ok "a check ignoring SIGTERM is killed: failed, timed out (took $((T1 - T0))s)" '[[ $R == *"@@status failed"* && $R == *"timed out after 1s"* ]] && ((T1 - T0 <= 9))'
sleep .3
ok "it and its children are gone" '! (while read -r p; do alive "$p" && exit 0; done <"$PIDS"; exit 1)'
mock checkupdates '(setsid sleep 60 & echo $! >>"'"$PIDS"'"); echo "a 1 -> 2"; exit 0'
T0=$(date +%s); R=$(U "$S" check-repo); T1=$(date +%s)
ok "a detached process keeping output open doesn't hold the check" '[[ $R == $'"'"'a 1 -> 2\n@@status ok'"'"' ]] && ((T1 - T0 <= 2))'

echo "## \$TERMINAL as a shell would read it"
new; mock yay; mock kitty
mock foot 'printf "<%s>" "$@" >"$LOG.argv"'
TERMINAL='foot --title "Nirvana upgrade" --app-id=x'; U "$S" launch; sleep .3
ok "a quoted argument stays one word" '[[ $(cat $LOG.argv) == "<--title><Nirvana upgrade><--app-id=x><-e><$S><run><"*">" ]]'
new; mock yay; mock foot 'printf "<%s>" "$@" >"$LOG.argv"'
TERMINAL="foot --title 'a  b' c\\ d"; U "$S" launch; sleep .3
ok "single quotes, double spaces and backslashes too" '[[ $(cat $LOG.argv) == "<--title><a  b><c d><-e><$S><run><"*">" ]]'
new; mock yay; mock foot 'printf "<%s>" "$@" >"$LOG.argv"'
TERMINAL="foot --title \$(touch $C/pwned) \`id\`"; U "$S" launch; sleep .3
ok "nothing in it is expanded or run" '[[ ! -e $C/pwned && $(cat $LOG.argv) == "<--title><\$(touch><$C/pwned)><\`id\`><-e><$S><run><"*">" ]]'
new; mock yay; mock foot
TERMINAL='foot --title "unclosed'
ok "an unmatched quote: refused, says why, opens nothing" 'U $S launch 2>&1 | grep -q "unmatched quote" && [[ ! -s $LOG ]]'

echo "## upgrade backends"
new; mock yay; mock paru; mock sudo; mock pacman
ok "yay first" 'U $S probe | grep -qx backend=yay'
rm "$M/yay"; ok "then paru" 'U $S probe | grep -qx backend=paru'
rm "$M/paru"; ok "then sudo + pacman" 'U $S probe | grep -qx backend=sudo-pacman'
rm "$M/sudo"; term
ok "nothing usable: backend=none" 'U $S probe | grep -qx backend=none'
ok "and launch refuses with code 6, opening nothing" 'U $S launch 2>/dev/null; [[ $? == 6 ]] && ! grep -q ^kitty $LOG'
root_only "root backend" && ok "as root: pacman" 'env -i PATH=$M:$BASE HOME=$H NIRVANA_OMARCHY_DIRS= $S probe | grep -qx backend=pacman'

echo "## Omarchy, as the tests point it"
new; mock checkupdates; mock yay; term
mkdir -p "$C/omarchy"
ok "found: probe says so" 'U $S probe | grep -qx managed=omarchy'
ok "checks, launch and run all refuse, running nothing" 'U $S check-repo | grep -q unavailable && U $S check-aur | grep -q unavailable && ! U $S launch 2>/dev/null && [[ ! -s $LOG ]]'
rmdir "$C/omarchy"
ok "not found: not managed (whatever this machine is)" 'U $S probe | grep -qx managed='

echo "## private state, never a shared /tmp"
new; mock yay; term; RTX=$RT; RT=
U "$S" launch; until_st "done 0"
ok "no XDG_RUNTIME_DIR: state in ~/.cache/nirvana-upgrade, yours, mode 700" '[[ $(stat -c "%a %u" $H/.cache/nirvana-upgrade) == "700 $NB" && -f $H/.cache/nirvana-upgrade/result ]]'
RT=$RTX; chmod 755 "$RT"; U "$S" status >/dev/null
ok "a runtime folder that isn't private (755) isn't used" '[[ ! -e $RT/nirvana-upgrade ]]'
chmod 700 "$RT"; mkdir -p "$C/elsewhere"; own "$NB" "$C/elsewhere"; ln -s "$C/elsewhere" "$RT/nirvana-upgrade"; own -h "$NB" "$RT/nirvana-upgrade"
ok "its folder replaced by a link: refused" '! U $S status 2>/dev/null && [[ -z $(ls -A $C/elsewhere) ]]'
new; mkdir -m 777 "$RT/nirvana-upgrade"; own "$NB" "$RT/nirvana-upgrade"
ok "its folder not 700: refused" '! U $S status 2>/dev/null'
new; mkdir -m 700 "$RT/nirvana-upgrade"
root_only "folder owned by someone else" && ok "its folder owned by someone else: refused" '! U $S status 2>/dev/null'

echo "## launch tokens: unique, expiring, single use"
new; mock yay 'echo "yay ran" >>"$LOG"'; mock kitty 'track; echo "$@" >"'"$C"'/argv"'
U "$S" launch; sleep .3; TOK=$(sed 's/.* //' "$C/argv")
ok "launch passes a random 128-bit token" '[[ $TOK =~ ^[0-9a-f]{32}$ ]]'
new2tok=$(cat "$RT/nirvana-upgrade/launch.$TOK")
ok "which lapses in 30 s" '(( new2tok - $(date +%s) <= 30 && new2tok - $(date +%s) >= 28 ))'
echo $(($(date +%s) - 1)) >"$RT/nirvana-upgrade/launch.$TOK"
ok "a lapsed token: the terminal starting late upgrades nothing" 'U $S run $TOK <<<y | grep -q "lapsed" && ! grep -q "yay ran" $LOG'
ok "and it's gone" '[[ $(token_files) == 0 && $(st) == idle ]]'
new; mock yay 'echo "yay ran" >>"$LOG"'; mock kitty 'track; echo "$@" >"'"$C"'/argv"'
U "$S" launch; sleep .3; TOK=$(sed 's/.* //' "$C/argv")
U "$S" run "$TOK" <<<y >/dev/null
ok "a good token: upgrades once" '[[ $(grep -c "yay ran" $LOG) == 1 ]]'
ok "used again: refused" 'U $S run $TOK <<<y | grep -q "already started" && [[ $(grep -c "yay ran" $LOG) == 1 ]]'
ok "no token: refused" 'U $S run <<<y | grep -q "wasn.t opened by the shell" && [[ $(grep -c "yay ran" $LOG) == 1 ]]'
ok "a made-up or path-like token: refused" 'U $S run 0123456789abcdef0123456789abcdef <<<y | grep -q "already started" && U $S run ../../../etc/passwd <<<y | grep -q "wasn.t opened" && [[ $(grep -c "yay ran" $LOG) == 1 ]]'
ok "the internal step can't be used to skip the token" 'U $S upgrade 0123456789abcdef0123456789abcdef none <<<y | grep -q "wasn.t started from the shell" && [[ $(grep -c "yay ran" $LOG) == 1 ]]'
new; mock yay; mock kitty 'track'
U "$S" launch
ok "while its terminal hasn't started: launching" '[[ $(st) == launching ]]'
ok "and another launch is refused" '! U $S launch 2>/dev/null && [[ $(grep -c ^kitty $LOG) == 1 ]]'
for f in "$RT"/nirvana-upgrade/launch.*; do echo $(($(date +%s) - 1)) >"$f"; done
ok "once it lapses: idle, and a new launch works" '[[ $(st) == idle ]] && U $S launch && sleep .3 && [[ $(grep -c ^kitty $LOG) == 2 ]]'
new; mock yay 'sleep 1'; slowterm 1.5
for i in 1 2 3 4 5; do U "$S" launch 2>/dev/null & done; wait; sleep .4
ok "five launches at once, terminal slow to start: one window" '[[ $(grep -c ^kitty $LOG) == 1 && $(token_files) == 1 ]]'
ok "then running, then done" 'until_st running 4 && until_st "done 0" 4'

echo "## one upgrade at a time, even if the window's script is killed"
new; mock yay 'track; exec sleep 4'; term
U "$S" launch; until_st running; until_in "^sleep\|yay -Syu" "$LOG"; RUN=$(cat "$C/run")
kill -KILL "$RUN"; sleep .3
ok "yay still working: still running" '[[ $(st) == running ]]'
ok "so launch refuses" '! U $S launch 2>/dev/null && [[ $(grep -c ^kitty $LOG) == 1 ]]'
ok "once it has finished: free (no result, it was cut short)" 'until_st idle 6'
new; mock sudo 'track; exec 9>&-; "$@"'; mock pacman 'track; exec sleep 4'; term
U "$S" launch; until_in "^pacman -Syu" "$LOG"; RUN=$(cat "$C/run")
kill -KILL "$RUN"; sleep .3
ok "the record of what's running points at a live process" 'read -r P _ <$RT/nirvana-upgrade/active && alive "$P"'
ok "sudo-pacman, window's script killed, pacman working: still running" '[[ $(st) == running ]]'
ok "and launch refuses" '! U $S launch 2>/dev/null && [[ $(grep -c ^kitty $LOG) == 1 ]]'
ok "once pacman has finished: free" 'until_st idle 6'
ok "a recorded PID reused by something else doesn't count" 'echo "$$ 1" >$RT/nirvana-upgrade/active; [[ $(st) == idle ]]'

echo "## signals reach the package manager, and are waited out"
new; mock yay 'track; trap "kill \$!; echo got-INT >>\"$LOG\"; exit 130" INT; sleep 5 & echo ready >>"$LOG"; wait'; term
U "$S" launch; until_in ready "$LOG"; RUN=$(cat "$C/run")
kill -INT -- -"$(ps -o pgid= "$RUN" | tr -d ' ')"
ok "Ctrl+C reaches yay, and its code is kept: done 130" 'until_st "done 130" && grep -q got-INT $LOG'
new; mock yay 'track; trap "kill \$!; echo got-HUP >>\"$LOG\"; sleep 1; exit 0" HUP; sleep 5 & echo ready >>"$LOG"; wait'; term
U "$S" launch; until_in ready "$LOG"; RUN=$(cat "$C/run")
kill -HUP -- -"$(ps -o pgid= "$RUN" | tr -d ' ')"; sleep .4
ok "window closed: yay gets the hangup, and is waited for" 'grep -q got-HUP $LOG && [[ $(st) == running ]]'
ok "the result is its own exit code: done 0" 'until_st "done 0"'
new; mock yay '(setsid sleep 20 9>&- >/dev/null 2>&1 & echo $! >>"'"$PIDS"'"); exit 0'; term
U "$S" launch
ok "a daemon that closes its descriptors (as gpg-agent does) doesn't hold it" 'until_st "done 0"'

echo "## the systemd scope, and no unsafe fallback"
new; mock systemctl 'exit 0'; mock systemd-run 'while [[ $1 != -- ]]; do shift; done; shift; exec "$@"'; mock yay; term
U "$S" launch; until_st "done 0"
ok "runs in a scope of its own, named for its token, without asking" 'grep -qE "^systemd-run --user --scope --quiet --collect --unit=nirvana-upgrade-[0-9a-f]{32} --description=.* -- $S upgrade [0-9a-f]{32} scope$" $LOG && ! grep -q "Upgrade anyway" $LOG.out && [[ $(grep -c "^yay -Syu" $LOG) == 1 ]]'
new; mock systemctl 'exit 0'; mock systemd-run 'echo "Failed to start transient scope unit" >&2; exit 1'; mock yay; KEY=n; term
U "$S" launch; until_in "Press any key" "$LOG.out"
ok "no scope possible: asks first; no: nothing runs" 'grep -q "Upgrade anyway" $LOG.out && grep -q "Nothing was changed" $LOG.out && ! grep -q "^yay" $LOG'
ok "and its token is used up" '[[ $(token_files) == 0 && $(st) == idle ]]'
new; mock systemctl 'exit 0'; mock systemd-run 'exit 1'; mock yay; KEY=y; term
U "$S" launch
ok "yes: upgrades once, without a scope" 'until_st "done 0" && [[ $(grep -c "^yay -Syu" $LOG) == 1 ]]'
new; mock systemctl 'exit 1'; mock systemd-run 'echo SHOULD-NOT >>"$LOG"'; mock yay; KEY=; term
U "$S" launch; until_in "Press any key" "$LOG.out"
ok "no user session: asks too; no answer means no" 'grep -q "no systemd user session" $LOG.out && ! grep -qE "^yay|SHOULD-NOT" $LOG'
ok "the window says not to close it" 'new; mock yay; term; U $S launch; until_st "done 0"; grep -q "Don.t close this window" $LOG.out'

echo "## what an upgrade shows"
new; term; mock yay 'echo "yay output"; echo "yay warning" >&2'; mock sudo
U "$S" launch; until_st "done 0"
ok "yay -Syu as you: no sudo, no --noconfirm; output, errors and the wait for a key all shown" 'grep -qx "yay -Syu" $LOG && ! grep -qE "^sudo|noconfirm" $LOG && grep -q "yay warning" $LOG.out && grep -q "Press any key" $LOG.out'
new; term; mock sudo '"$@"'; mock pacman 'echo "error: failed to commit transaction" >&2; exit 1'
U "$S" launch
ok "sudo pacman -Syu; failure shown and kept: done 1" 'until_st "done 1" && grep -qx "sudo pacman -Syu" $LOG && grep -q "failed to commit" $LOG.out'
ok "checks never upgrade or ask for a password" '! grep -qE -- "-S|^sudo" $W/c1/log $W/c2/log'

echo "## v3.1: claimed tokens lapse too, and launch preparation isn't an upgrade"
new; mock systemctl 'exit 1'; mock yay 'echo "yay ran" >>"$LOG"'
mock kitty "echo \$\$ >\"$C/run\"; track; while [[ \$1 != -e ]]; do shift; done; shift; exec \"\$@\" < <(until [[ -e $C/answer ]]; do sleep .1; done; echo y) >>\"\$LOG.out\" 2>&1"
U "$S" launch; until_in "Upgrade anyway" "$LOG.out"
for f in "$RT"/nirvana-upgrade/claimed.*; do echo $(($(date +%s) - 1)) >"$f"; done
touch "$C/answer"; until_in "Press any key" "$LOG.out"
ok "its claim lapses while the question waits (nothing polling): yes upgrades nothing" 'sleep .3; ! grep -q "yay ran" $LOG && grep -q "lapsed" $LOG.out'
ok "and the claim is gone" '[[ $(token_files) == 0 ]]'
new; mock systemctl 'exit 1'; mock yay 'echo "yay ran" >>"$LOG"'
mock kitty "echo \$\$ >\"$C/run\"; track; while [[ \$1 != -e ]]; do shift; done; shift; exec \"\$@\" < <(until [[ -e $C/answer ]]; do sleep .1; done; echo y) >>\"\$LOG.out\" 2>&1"
U "$S" launch; until_in "Upgrade anyway" "$LOG.out"; touch "$C/answer"
ok "a claim still good when answered: upgrades, once" 'until_st "done 0" && [[ $(grep -c "yay ran" $LOG) == 1 ]]'
new; mock yay; mock kitty 'track'
mock od 'sleep 1.5; exec "'"$(type -P od)"'" "$@"'
U "$S" launch & LP=$!
SEEN=; for i in $(seq 12); do SEEN+=" $(st)"; sleep .1; done; wait $LP
ok "while launch prepares: never \"running\" (seen:$(echo $SEEN | tr ' ' '\n' | sort -u | tr '\n' ' '))" '[[ $SEEN != *running* ]]'
ok "then launching" '[[ $(st) == launching ]]'
new; mock yay 'track; sleep 1'; term; mock od 'sleep .5; exec "'"$(type -P od)"'" "$@"'
U "$S" launch & LP=$!
SEEN=; for i in $(seq 40); do SEEN+="$(st),"; sleep .1; done; wait $LP
SEQ=$(tr , '\n' <<<"$SEEN" | uniq | paste -sd,)
ok "a whole run, polled: launching, running, done, never back (seen: $SEQ)" '[[ $SEQ =~ ^(idle,)?(launching,)?running,done\ 0,?$ ]]'

echo "$n checks: $([[ $bad == 0 ]] && echo all passed || echo FAILURES)"
exit "$bad"
