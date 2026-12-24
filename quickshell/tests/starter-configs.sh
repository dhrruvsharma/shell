#!/usr/bin/env bash
# Tests for the starter compositor configs, dotfiles-defaults/hypr/hyprland.lua
# and dotfiles-defaults/niri/config.kdl, together with the shell's own key
# files (hypr/quickshell.lua, niri/quickshell.kdl) they load. Read-only:
# everything it writes goes to a temporary folder.
#
#     quickshell/tests/starter-configs.sh
#     NIRVANA_STARTERS_STRICT=1 quickshell/tests/starter-configs.sh   (CI)
#
# Text checks run anywhere (bash, awk, grep, sed):
#   - no graphics-vendor, monitor or device settings, nor left-handed input;
#   - opaque windows, and no window rules for particular apps;
#   - no clipboard history started at login;
#   - SUPER + L (Mod+L) left free for screen locking;
#   - nothing started at login but the shell;
#   - every program a key or autostart runs is in DEPS below, named in the
#     starter's own comments, and installed by install.sh; every shell
#     script one runs exists and is executable; every `qs ipc call TARGET
#     FUNCTION` names a handler and function shell.qml has; nothing is
#     started through os.execute or io.popen.
# Evaluated checks, when the tools are there (all required when
# NIRVANA_STARTERS_STRICT=1):
#   - lua: the Hyprland config is run through scripts/keybinds-probe.lua,
#     with Hyprland's API stubs when installed (strict: required), so loops
#     and variables come out resolved: no key bound twice, SUPER + L free,
#     and every command it binds is one the text checks saw; and through
#     tests/hypr-starts.lua, so every command it starts (as it loads, or in
#     its callbacks) is one the text checks saw too;
#   - niri: `niri validate` on the starter and the shell's key file;
#   - no key bound twice in the niri files (text, always).
# Seeding: install.sh's own seed_dotfiles(), run in a temporary home, creates
# missing starters and leaves every existing config as it was.
#
# Exits 0 if all pass, 1 if a check failed, 2 if it couldn't check (a tool
# strict mode needs is missing, or install.sh is no longer laid out as
# expected). It reads the configs as text where it can't run them, so it
# accepts only the plain forms the starters use (string literals, local
# variables); anything else in a key's command is a failure to read, not
# a pass.
set -u
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
STRICT=${NIRVANA_STARTERS_STRICT:-0}
HYPR_START=$ROOT/dotfiles-defaults/hypr/hyprland.lua
HYPR_SHELL=$ROOT/hypr/quickshell.lua
NIRI_START=$ROOT/dotfiles-defaults/niri/config.kdl
NIRI_SHELL=$ROOT/niri/quickshell.kdl
INSTALLER=$ROOT/quickshell/install.sh
SCRIPTS=$ROOT/quickshell/scripts

# What the keys and autostarts may run, and the package each comes from.
# Each must be installed by install.sh (for its compositor). The shell's own
# scripts are checked separately (they exist, and are executable).
DEPS=(
    kitty:kitty
    wpctl:wireplumber
    brightnessctl:brightnessctl
    playerctl:playerctl
    qs:quickshell
    quickshell:quickshell
)
# The shell itself: allowed without being named in a starter's comments.
SELF=(qs quickshell)
# Wrappers whose arguments are the command (the shell's qs-nothp too).
WRAPPERS=(exec env setsid nohup)

W=$(mktemp -d) || exit 2
trap 'rm -rf -- "$W"' EXIT
n=0 bad=0
ok() { n=$((n + 1)); echo "ok   $*"; }
fail() { n=$((n + 1)); bad=1; echo "FAIL $*"; }
cant() { echo "couldn't check: $*" >&2; exit 2; }
none() { # NAME OUTPUT-OF-A-SEARCH: ok if empty
    if [[ -z $2 ]]; then ok "$1"; else fail "$1"; sed 's/^/     /' <<<"$2"; fi
}
check() { # check NAME COMMAND...: ok if COMMAND succeeds
    local name=$1; shift
    if "$@"; then ok "$name"; else fail "$name"; fi
}
# Every tool it uses, so none missing can make a comparison come out equal.
for c in awk grep sed sort uniq cut paste tr wc head tail cat cp mkdir find cmp stat readlink \
    sha256sum xargs comm touch chmod ln realpath dirname env; do
    command -v "$c" >/dev/null || cant "$c is not installed"
done
printf 'x\n' | grep -qP '\Qx\E' 2>/dev/null || cant "grep can't match Perl-style patterns (grep -P)"
for f in "$HYPR_START" "$HYPR_SHELL" "$NIRI_START" "$NIRI_SHELL" "$INSTALLER"; do
    [[ -r $f ]] || cant "$f not found"
done

# ── Reading the files ────────────────────────────────────────────────────────
# Each file is split, line for line, into its code (comments blanked), its
# shape (code with strings emptied, for braces and keys) and its comments.

split_lua() { # FILE PREFIX
    awk -v code="$2.code" -v shape="$2.shape" -v com="$2.com" '
    BEGIN { lc = 0; ls = 0 }   # in a --[[ ]] comment / a [[ ]] string
    {
        c = ""; s = ""; m = ""; line = $0; i = 1; L = length(line)
        while (i <= L) {
            ch = substr(line, i, 1); two = substr(line, i, 2)
            if (lc) { if (two == "]]") { lc = 0; i += 2 } else { m = m ch; i++ } continue }
            if (ls) { if (two == "]]") { ls = 0; c = c "]]"; s = s "]]"; i += 2 } else { c = c ch; i++ } continue }
            if (two == "--") {
                if (substr(line, i + 2, 2) == "[[") { lc = 1; i += 4; continue }
                m = m substr(line, i + 2); break
            }
            if (two == "[[") { ls = 1; c = c "[["; s = s "[["; i += 2; continue }
            if (ch == "\"" || ch == "\047") {
                q = ch; j = i + 1
                while (j <= L && substr(line, j, 1) != q) { if (substr(line, j, 1) == "\\") j++; j++ }
                c = c substr(line, i, j - i + 1); s = s q q; i = j + 1; continue
            }
            c = c ch; s = s ch; i++
        }
        print c > code; print s > shape; print m > com
    }' "$1"
}

# KDL's /- comments out what follows it: a whole node (to the end of its
# line, its `;`, or its children's closing brace) when it starts the node,
# or a children block (`node /-{ ... }`) after it. A /- before an argument
# or a property can't be read here, and is written to PREFIX.bad.
split_kdl() { # FILE PREFIX
    awk -v code="$2.code" -v shape="$2.shape" -v com="$2.com" -v bad="$2.bad" '
    BEGIN { bc = 0; sd = 0; sdd = 0; sdt = 0; printf "" > bad }
    {
        c = ""; s = ""; m = ""; line = $0; i = 1; L = length(line); seg = ""
        while (i <= L) {
            ch = substr(line, i, 1); two = substr(line, i, 2)
            if (bc) { if (two == "*/") { bc = 0; i += 2 } else { m = m ch; i++ } continue }
            if (two == "/*") { bc = 1; i += 2; continue }
            if (two == "//") { m = m substr(line, i + 2); break }
            str = ""
            if (ch == "\"") {
                j = i + 1
                while (j <= L && substr(line, j, 1) != "\"") { if (substr(line, j, 1) == "\\") j++; j++ }
                str = substr(line, i, j - i + 1)
            } else if (match(substr(line, i), /^r#*"/)) {
                h = substr(line, i + 1, RLENGTH - 2); rest = substr(line, i + RLENGTH)
                k = index(rest, "\"" h)
                str = (k ? substr(line, i, RLENGTH + k + length(h)) : substr(line, i))
            }
            if (sd) {   # skipping what a /- commented out
                if (str != "") { m = m str; i += length(str); sdt = 1; continue }
                i++
                if (ch == "{") { sdd++; sdt = 1; m = m ch }
                else if (ch == "}" && sdd > 0) { m = m ch; if (--sdd == 0) sd = 0 }
                else if (ch == "}") { sd = 0; c = c ch; s = s ch; seg = "" }   # the parent closes: keep it
                else if (ch == ";" && sdd == 0) { sd = 0; m = m ch }
                else { m = m ch; if (ch !~ /[[:space:]]/) sdt = 1 }
                continue
            }
            if (two == "/-") {
                rest = substr(line, i + 2); sub(/^[[:space:]]*/, "", rest)
                if (seg ~ /^[[:space:]]*$/ || substr(rest, 1, 1) == "{") { sd = 1; sdd = 0; sdt = 0 }
                else print NR > bad
                m = m "/-"; i += 2; continue
            }
            if (str != "") { c = c str; s = s "\"\""; seg = seg str; i += length(str); continue }
            c = c ch; s = s ch; i++
            if (ch == ";" || ch == "{" || ch == "}") seg = ""; else seg = seg ch
        }
        if (sd && sdd == 0 && sdt) sd = 0   # a node ends with its line
        print c > code; print s > shape; print m > com
    }' "$1"
}

split_lua "$HYPR_START" "$W/hs"
split_lua "$HYPR_SHELL" "$W/hq"
split_kdl "$NIRI_START" "$W/ns"
split_kdl "$NIRI_SHELL" "$W/nq"
slashdash_ok() {
    local p r=0
    for p in ns:config.kdl nq:niri/quickshell.kdl; do
        while IFS= read -r l; do echo "     ${p#*:}:$l: a /- before an argument or property"; r=1; done <"$W/${p%%:*}.bad"
    done
    return $r
}

# Lines of code matching an extended regex, as "FILE:LINE: text".
code_has() { # PREFIX NAME REGEX [grep options]
    grep -nE ${4-} -- "$3" "$1.code" | sed "s|^|$2:|"
}

# The words of NAME=( ... ) in install.sh, comments left out.
installer_list() {
    awk -v n="$1" '
        !on && index($0, n "=(") == 1 { on = 1; $0 = substr($0, length(n) + 3) }
        on { sub(/#.*/, ""); if (index($0, ")")) { print substr($0, 1, index($0, ")") - 1); exit } print }
    ' "$INSTALLER" | tr -s ' \t' '\n\n' | sed '/^$/d'
}
for l in PACMAN_PKGS HYPR_PKGS NIRI_PKGS; do
    installer_list "$l" >"$W/$l"
    [[ -s $W/$l ]] || cant "no $l=( ... ) list in install.sh"
done
grep -q 'pkgs+=(quickshell)' "$INSTALLER" || cant "install.sh no longer adds quickshell as expected"
{ cat "$W/PACMAN_PKGS"; echo quickshell; } >"$W/base-pkgs"

# ── Commands ─────────────────────────────────────────────────────────────────
# Each command a key or autostart runs, one per line, as "KIND<TAB>COMMAND"
# (KIND: bind or start), into PREFIX.cmds; what can't be read, as failures.

lua_local() { # PREFIX NAME: the string a `local NAME = "..."` holds
    sed -nE "s/^[[:space:]]*local[[:space:]]+$2[[:space:]]*=[[:space:]]*\"([^\"\\\\]*)\"[[:space:]]*\$/\\1/p" "$1.code" | head -n 1
}

# Every mention of exec_cmd must be hl.exec_cmd(...) (run as the config
# loads, or in its callbacks: KIND start) or hl.dsp.exec_cmd(...) (a key:
# KIND bind), spaces allowed around the dots and before the brackets, with
# one string, `os.getenv("HOME") .. "string"` or a local string variable
# inside, on one line. Anything else is a failure to read.
lua_commands() { # PREFIX NAME
    local p=$1 name=$2 line code rest before after prefix kind cmd v
    : >"$p.cmds"
    while IFS= read -r line; do
        code=${line#*:}
        rest=$code
        while [[ $rest == *exec_cmd* ]]; do
            before=${rest%%exec_cmd*}
            after=${rest#*exec_cmd}
            rest=$after
            [[ $before =~ [A-Za-z0-9_]$ || $after =~ ^[A-Za-z0-9_] ]] && continue # another word
            prefix=$(sed -E 's/[[:space:]]*\.[[:space:]]*/./g; s/[[:space:]]+$//' <<<"$before")
            if [[ $prefix =~ (^|[^A-Za-z0-9_.])hl\.dsp\.$ ]]; then
                kind=bind
            elif [[ $prefix =~ (^|[^A-Za-z0-9_.])hl\.$ ]]; then
                kind=start
            else
                fail "$name:${line%%:*}: exec_cmd used in a way this test can't read; call hl.exec_cmd(...) or hl.dsp.exec_cmd(...): ${code:0:80}"
                continue
            fi
            if [[ $after =~ ^[[:space:]]*\([[:space:]]*\"([^\"\\]*)\"[[:space:]]*\)(.*)$ ]]; then
                cmd=${BASH_REMATCH[1]} rest=${BASH_REMATCH[2]}
            elif [[ $after =~ ^[[:space:]]*\([[:space:]]*os[[:space:]]*\.[[:space:]]*getenv[[:space:]]*\([[:space:]]*\"HOME\"[[:space:]]*\)[[:space:]]*\.\.[[:space:]]*\"(/[^\"\\]*)\"[[:space:]]*\)(.*)$ ]]; then
                cmd="~${BASH_REMATCH[1]}" rest=${BASH_REMATCH[2]}
            elif [[ $after =~ ^[[:space:]]*\([[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*\)(.*)$ ]] &&
                v=$(lua_local "$p" "${BASH_REMATCH[1]}") && [[ -n $v ]]; then
                cmd=$v rest=${BASH_REMATCH[2]}
            else
                fail "$name:${line%%:*}: a command this test can't read; write it as a string, on one line: exec_cmd${after:0:60}"
                continue
            fi
            printf '%s\t%s\n' "$kind" "$cmd" >>"$p.cmds"
        done
    done < <(grep -n 'exec_cmd' "$p.code")
}

kdl_commands() { # PREFIX NAME
    local p=$1 name=$2 line code rest node args kind cmd
    : >"$p.cmds"
    while IFS= read -r line; do
        code=${line#*:}
        rest=$code
        while [[ $rest =~ (^|[[:space:]{;])(spawn(-sh)?(-at-startup)?)[[:space:]]+(.*)$ ]]; do
            node=${BASH_REMATCH[2]}
            rest=${BASH_REMATCH[5]}
            [[ $node == *-at-startup ]] && kind=start || kind=bind
            args=()
            while [[ $rest =~ ^\"([^\"\\]*)\"[[:space:]]*(.*)$ ]]; do
                args+=("${BASH_REMATCH[1]}")
                rest=${BASH_REMATCH[2]}
            done
            if ((${#args[@]} == 0)) || [[ $rest =~ ^[^\;}]*[\"#] ]]; then
                fail "$name:${line%%:*}: a $node this test can't read; use plain strings: ${code:0:80}"
                break
            fi
            if [[ $node == spawn-sh* ]]; then
                ((${#args[@]} == 1)) || { fail "$name:${line%%:*}: $node takes one string: $code"; break; }
                cmd=${args[0]}
            else
                cmd="${args[*]}" # spawn "prog" "arg"...: run as words
            fi
            printf '%s\t%s\n' "$kind" "$cmd" >>"$p.cmds"
        done
    done < <(grep -nE '(^|[[:space:]{;])spawn' "$p.code")
}

lua_commands "$W/hs" "hyprland.lua"
lua_commands "$W/hq" "hypr/quickshell.lua"
kdl_commands "$W/ns" "config.kdl"
kdl_commands "$W/nq" "niri/quickshell.kdl"

# The programs and scripts a shell command runs: "prog NAME" or
# "script NAME" lines, or "bad WHY".
programs_of() {
    local cmd=$1 seg w words i
    cmd=${cmd//'$('/;}
    cmd=${cmd//'`'/;}
    cmd=${cmd//'&&'/;}
    cmd=${cmd//'||'/;}
    cmd=${cmd//|/;}
    cmd=${cmd//&/;}
    IFS=';' read -ra segs <<<"$cmd"
    for seg in "${segs[@]}"; do
        read -ra words <<<"$seg"
        i=0
        while ((i < ${#words[@]})); do
            w=${words[i]}
            if [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || [[ " ${WRAPPERS[*]} " == *" $w "* ]]; then
                i=$((i + 1)); continue
            fi
            if [[ $w =~ ^(~|\$HOME|\$\{HOME\})/\.config/quickshell/scripts/([A-Za-z0-9._-]+)$ ]]; then
                echo "script ${BASH_REMATCH[2]}"
                # qs-nothp runs its arguments
                [[ ${BASH_REMATCH[2]} == qs-nothp ]] && { i=$((i + 1)); continue; }
            elif [[ $w == */* || $w == ~* || $w == \$* ]]; then
                echo "bad runs a program by path or variable: $w"
            else
                echo "prog $w"
            fi
            break
        done
    done
}

NOT_EXEC='(^|[^A-Za-z0-9_])(os[[:space:]]*\.[[:space:]]*execute|io[[:space:]]*\.[[:space:]]*popen)([^A-Za-z0-9_]|$)'
dep_pkg() { local d; for d in "${DEPS[@]}"; do [[ ${d%%:*} == "$1" ]] && { echo "${d#*:}"; return 0; }; done; return 1; }
is_self() { [[ " ${SELF[*]} " == *" $1 "* ]]; }

# commands_ok PREFIX NAME COMPOSITOR-LIST DOC-PREFIX: every program known,
# documented (in DOC-PREFIX's comments, for the starters) and installed.
commands_ok() {
    local p=$1 name=$2 list=$3 doc=$4 kind cmd what x pkg seen=0
    while IFS=$'\t' read -r kind cmd; do
        seen=1
        while read -r what x; do
            case $what in
                bad) fail "$name: '$cmd' $x" ;;
                script)
                    [[ -f $SCRIPTS/$x && -x $SCRIPTS/$x ]] || fail "$name: '$cmd' runs scripts/$x, which isn't an executable script in the shell"
                    ;;
                prog)
                    if ! pkg=$(dep_pkg "$x"); then
                        fail "$name: '$cmd' runs $x, which isn't in this test's DEPS (add it, with its package, if the starter should run it)"
                    elif ! grep -qxF -- "$pkg" "$W/base-pkgs" && ! grep -qxF -- "$pkg" "$W/$list"; then
                        fail "$name: '$cmd' needs $pkg, which install.sh doesn't install"
                    elif [[ -n $doc ]] && ! is_self "$x" && ! grep -qwF -- "$x" "$doc.com"; then
                        fail "$name: '$cmd' runs $x, which the starter's comments don't mention"
                    elif [[ -n $doc ]] && ! is_self "$x" && [[ $pkg != "$x" ]] && ! grep -qwF -- "$pkg" "$doc.com"; then
                        fail "$name: '$cmd' needs $pkg, which the starter's comments don't mention"
                    fi
                    ;;
            esac
        done < <(programs_of "$cmd")
    done <"$p.cmds"
    ((seen)) || fail "$name: no commands found at all (the test can't read the file)"
}

echo "## Commands and their dependencies"
before=$bad
commands_ok "$W/hs" "hyprland.lua" HYPR_PKGS "$W/hs"
commands_ok "$W/hq" "hypr/quickshell.lua" HYPR_PKGS ""
commands_ok "$W/ns" "config.kdl" NIRI_PKGS "$W/ns"
commands_ok "$W/nq" "niri/quickshell.kdl" NIRI_PKGS ""
((bad == before)) && ok "every key and autostart runs a known, installed, documented program or shell script"
check "niri files: every /- comment can be read" slashdash_ok
none "Hyprland files start nothing through os.execute or io.popen" \
    "$( { code_has "$W/hs" hyprland.lua "$NOT_EXEC"; code_has "$W/hq" hypr/quickshell.lua "$NOT_EXEC"; } )"

# Every `qs ipc call TARGET FUNCTION` names an IpcHandler in the shell's QML
# (the standalone packages under packaging/ left out), and a function it has.
find "$ROOT/quickshell" -path "$ROOT/quickshell/packaging" -prune -o -name '*.qml' -print0 | sort -z | xargs -0r awk '
    FNR == 1 { depth = 0; inh = 0 }
    /IpcHandler[[:space:]]*\{/ { inh = 1; d = depth; t = "" }
    inh && match($0, /target:[[:space:]]*"[^"]+"/) { t = substr($0, RSTART, RLENGTH); sub(/^target:[[:space:]]*"/, "", t); sub(/"$/, "", t) }
    inh && t != "" && match($0, /function[[:space:]]+[A-Za-z0-9_]+[[:space:]]*\(/) {
        f = substr($0, RSTART, RLENGTH); sub(/^function[[:space:]]+/, "", f); sub(/[[:space:]]*\($/, "", f); print t " " f
    }
    { o = gsub(/\{/, "{"); c = gsub(/\}/, "}"); depth += o - c; if (inh && depth <= d) inh = 0 }
' | sort -u >"$W/ipc"
grep -qx 'screenRecord toggle' "$W/ipc" || cant "found no IpcHandler for screenRecord in the shell's QML"
ipc_ok() {
    local p name kind cmd r=0
    for p in hs:hyprland.lua hq:hypr/quickshell.lua ns:config.kdl nq:niri/quickshell.kdl; do
        name=${p#*:}
        while IFS=$'\t' read -r kind cmd; do
            [[ $cmd =~ ^(qs|quickshell)([[:space:]]+-c[[:space:]]+[^[:space:]]+)?[[:space:]]+ipc[[:space:]]+call[[:space:]]+([^[:space:]]+)[[:space:]]+([^[:space:]]+) ]] || continue
            grep -qxF -- "${BASH_REMATCH[3]} ${BASH_REMATCH[4]}" "$W/ipc" ||
                { echo "     $name: '$cmd': the shell has no ${BASH_REMATCH[3]}.${BASH_REMATCH[4]}()"; r=1; }
        done <"$W/${p%%:*}.cmds"
    done
    return $r
}
check "every qs ipc call names a handler and function the shell has" ipc_ok

# Autostart: the shell only.
starts() { awk -F'\t' '$1 == "start" { print $2 }' "$1.cmds"; }
only_shell_starts() {
    local p=$1 cmd r=0
    [[ -n $(starts "$p") ]] || return 1
    while IFS= read -r cmd; do
        [[ $cmd =~ ^(exec[[:space:]]+)?~/\.config/quickshell/scripts/qs-nothp[[:space:]]+qs$ ]] || { echo "     starts: $cmd"; r=1; }
    done < <(starts "$p")
    return $r
}
check "hyprland.lua starts nothing at login but the shell" only_shell_starts "$W/hs"
check "config.kdl starts nothing at login but the shell" only_shell_starts "$W/ns"
check "the shell's key files start nothing at login" eval '[[ -z $(starts "$W/hq")$(starts "$W/nq") ]]'

# ── Hardware, devices, input ─────────────────────────────────────────────────
echo "## Hardware-neutral"
GPU='nvidia|nouveau|amdgpu|radeon|i915|LIBVA_DRIVER_NAME|VDPAU_DRIVER|GBM_BACKEND|__GLX_VENDOR|__GL_|__NV_|NVD_BACKEND|WLR_NO_HARDWARE_CURSORS|WLR_DRM_DEVICES|AQ_DRM_DEVICES|AQ_MGPU|DRI_PRIME|prime-run|optimus'
none "no graphics-vendor settings in hyprland.lua" "$(code_has "$W/hs" hyprland.lua "$GPU" -i)"
none "no graphics-vendor settings in config.kdl" "$(code_has "$W/ns" config.kdl "$GPU" -i)"
none "no device or monitor settings in hyprland.lua" "$(code_has "$W/hs" hyprland.lua 'hl\.(device|monitor)[[:space:]]*\(')"
none "no output or device settings in config.kdl" "$(code_has "$W/ns" config.kdl '(^|[[:space:]{])(output|map-to-output|tablet|touch)([[:space:]{]|$)')"
none "no left-handed input in hyprland.lua" "$(code_has "$W/hs" hyprland.lua 'left_handed[[:space:]]*=[[:space:]]*true')"
none "no left-handed input in config.kdl" "$(code_has "$W/ns" config.kdl 'left-handed')"
none "no home folders but the shell's in hyprland.lua" "$(code_has "$W/hs" hyprland.lua '(~|\$HOME|"HOME"\)[^"]*")/' | grep -vE '(~|\$HOME|"HOME"\)[[:space:]]*\.\.[[:space:]]*")/\.config/quickshell/scripts/')"
none "no home folders but the shell's in config.kdl" "$(code_has "$W/ns" config.kdl '(~|\$HOME)/' | grep -vE '(~|\$HOME)/\.config/quickshell/scripts/')"

# ── Look ─────────────────────────────────────────────────────────────────────
echo "## Opaque windows, no app rules"
opacity_ok() {
    local bad_lines
    bad_lines=$(grep -nE 'opacity' "$W/hs.code" | grep -vE '^[0-9]+:[[:space:]]*(active|inactive|fullscreen)_opacity[[:space:]]*=[[:space:]]*1(\.0+)?[[:space:]]*,?[[:space:]]*$')
    [[ -z $bad_lines ]] || { sed 's/^/     hyprland.lua:/' <<<"$bad_lines"; return 1; }
    grep -qE '^[[:space:]]*active_opacity[[:space:]]*=[[:space:]]*1(\.0+)?' "$W/hs.code" &&
        grep -qE '^[[:space:]]*inactive_opacity[[:space:]]*=[[:space:]]*1(\.0+)?' "$W/hs.code"
}
check "hyprland.lua: windows fully opaque, active and inactive" opacity_ok
none "config.kdl: no opacity settings" "$(code_has "$W/ns" config.kdl '(^|[[:space:]])opacity([[:space:]]|$)')"
none "hyprland.lua: window rules only for all windows" "$(code_has "$W/hs" hyprland.lua '(class|title|initial_class|initial_title|tag|xdg_tag)[[:space:]]*=[[:space:]]*"' | grep -vE 'class[[:space:]]*=[[:space:]]*"\.\*"')"
kdl_rules_ok() {
    local line r=0
    while IFS= read -r line; do
        [[ ${line#*:} =~ ^[[:space:]]*match[[:space:]]+app-id=r#\"firefox\$\"#[[:space:]]+title=\"\^Picture-in-Picture\$\"[[:space:]]*$ ]] ||
            { echo "     config.kdl:$line"; r=1; }
    done < <(grep -nE '(^|[[:space:]])match([[:space:]]|$)' "$W/ns.code")
    return $r
}
check "config.kdl: window rules only for all windows, and picture-in-picture" kdl_rules_ok

echo "## No clipboard history at login"
CLIP='cliphist|wl-paste|wl-clip-persist|clipman|clipse|copyq|cliphist'
none "hyprland.lua starts no clipboard history" "$(code_has "$W/hs" hyprland.lua "$CLIP")"
none "config.kdl starts no clipboard history" "$(code_has "$W/ns" config.kdl "$CLIP")"

# ── Keys ─────────────────────────────────────────────────────────────────────
echo "## Keys"
# Keys as one form: modifiers sorted and upper case (Mod and Super alike).
norm_key() {
    local k=${1^^} part key
    local -a parts mods=()
    k=${k// /}
    IFS='+' read -ra parts <<<"$k"
    key=${parts[-1]}
    for part in "${parts[@]:0:${#parts[@]}-1}"; do
        case $part in MOD | SUPER | WIN | LOGO | MOD4) part=SUPER ;; CONTROL) part=CTRL ;; esac
        mods+=("$part")
    done
    if ((${#mods[@]})); then
        printf '%s+%s\n' "$(printf '%s\n' "${mods[@]}" | sort -u | paste -sd+)" "$key"
    else
        printf '%s\n' "$key"
    fi
}

# niri: the binds at the top level of `binds { }`, by file and line.
kdl_binds() { # PREFIX NAME
    awk -v name="$2" '
    {
        line = $0
        if (depth == 0 && line ~ /^[[:space:]]*binds[[:space:]]*\{/) { inb = 1 }
        else if (inb && depth == 1 && match(line, /^[[:space:]]*[A-Za-z0-9_+]+/)) {
            k = substr(line, RSTART, RLENGTH); gsub(/[[:space:]]/, "", k); print k "\t" name ":" NR
        }
        n = gsub(/\{/, "{", line); m = gsub(/\}/, "}", line); depth += n - m
        if (depth == 0) inb = 0
    }' "$1.shape"
}
{ kdl_binds "$W/ns" config.kdl; kdl_binds "$W/nq" niri/quickshell.kdl; } >"$W/niri-binds"
[[ -s $W/niri-binds ]] || cant "found no niri binds to check"
while IFS=$'\t' read -r k where; do printf '%s\t%s\n' "$(norm_key "$k")" "$where"; done <"$W/niri-binds" | sort >"$W/niri-keys"
dups() { cut -f1 "$1" | uniq -d | while IFS= read -r k; do grep -P "^\Q$k\E\t" "$1" | cut -f2 | paste -sd' ' | sed "s/^/     $k: /"; done; }
none "niri: no key bound twice (starter and shell key file)" "$(dups "$W/niri-keys")"
none "niri: Mod+L free for screen locking" "$(grep -P '^SUPER\+L\t' "$W/niri-keys")"

# Hyprland, as text: the binds written as "KEYS" or mainMod .. "KEYS".
lua_keys() { # PREFIX NAME
    local mm line
    mm=$(lua_local "$1" mainMod)
    while IFS= read -r line; do
        if [[ ${line#*:} =~ hl\.bind\([[:space:]]*\"([^\"]+)\" ]]; then
            printf '%s\t%s\n' "${BASH_REMATCH[1]}" "$2:${line%%:*}"
        elif [[ -n $mm && ${line#*:} =~ hl\.bind\([[:space:]]*mainMod[[:space:]]*\.\.[[:space:]]*\"([^\"]+)\"[[:space:]]*, ]]; then
            printf '%s\t%s\n' "$mm${BASH_REMATCH[1]}" "$2:${line%%:*}"
        fi
    done < <(grep -n 'hl\.bind(' "$1.code")
}
{ lua_keys "$W/hs" hyprland.lua; lua_keys "$W/hq" hypr/quickshell.lua; } |
    while IFS=$'\t' read -r k where; do printf '%s\t%s\n' "$(norm_key "$k")" "$where"; done | sort >"$W/hypr-keys"
[[ -s $W/hypr-keys ]] || cant "found no Hyprland binds to check"
none "hyprland: SUPER + L free for screen locking (as written)" "$(grep -P '^SUPER\+L\t' "$W/hypr-keys")"
none "hyprland: no key bound twice (as written)" "$(dups "$W/hypr-keys")"

# ── Evaluated ────────────────────────────────────────────────────────────────
echo "## Evaluated"
need() { # TOOL WHAT: in strict mode a missing tool can't be skipped
    command -v "$1" >/dev/null && return 0
    ((STRICT)) && cant "$1 is not installed (NIRVANA_STARTERS_STRICT=1 needs it, for $2)"
    echo "skip $2: no $1"
    return 1
}

if need lua "the Hyprland config run through the keybinds probe" && need jq "reading the probe's answer"; then
    stubs=
    for s in /usr/share/hypr/stubs/hl.meta.lua /usr/share/hyprland/stubs/hl.meta.lua \
        $(find /usr/share /usr/local/share -path '*hypr*' -name hl.meta.lua 2>/dev/null | sort | head -n 1); do
        [[ -r $s ]] && { stubs=$s; break; }
    done
    ((STRICT)) && [[ -z $stubs ]] && cant "Hyprland's API stubs (hl.meta.lua) aren't installed: install hyprland"
    cfg=$W/hypr
    mkdir "$cfg"
    cp "$HYPR_START" "$ROOT/dotfiles-defaults/hypr/colors.lua" "$HYPR_SHELL" "$cfg/"
    if lua "$SCRIPTS/keybinds-probe.lua" "$cfg" "$cfg/hyprland.lua" "${stubs:-/nonexistent}" >"$W/probe.json" 2>"$W/probe.err" &&
        jq -e 'type == "object" and (.ok | type) == "boolean" and ((.binds | type) == "array" or .binds == {})' "$W/probe.json" >/dev/null 2>&1; then
        if jq -e '.ok' "$W/probe.json" >/dev/null; then
            ok "the Hyprland config runs${stubs:+, every dispatcher checked against the Hyprland API stubs}"
        else
            fail "the Hyprland config fails to run: $(jq -r .error "$W/probe.json" | head -n 3)"
        fi
        ((STRICT)) && ! jq -e '.strict' "$W/probe.json" >/dev/null && fail "the probe didn't use Hyprland's API stubs"
        # (An empty list comes out as {}. The submap goes last: read merges
        # empty tab-separated fields.)
        jq -r '(.binds | arrays)[] | ["\(.file):\(.line)", .keys, (.submap // "")] | @tsv' "$W/probe.json" |
            while IFS=$'\t' read -r where k sub; do printf '%s\t%s\n' "$(norm_key "$k")${sub:+ in $sub}" "$where"; done | sort >"$W/hypr-eval"
        [[ -s $W/hypr-eval ]] && ok "the probe found $(wc -l <"$W/hypr-eval") Hyprland binds" || fail "the probe found no Hyprland binds"
        none "hyprland: no key bound twice (evaluated, loops included)" "$(dups "$W/hypr-eval")"
        none "hyprland: SUPER + L free for screen locking (evaluated)" "$(grep -P '^SUPER\+L\t' "$W/hypr-eval")"
        # Every command it binds is one the text checks read and checked.
        unread=$(jq -r '(.binds | arrays)[] | select(.dsp.path == "exec_cmd") | "\(.file)\t\(.dsp.args[0] | tostring)"' "$W/probe.json" |
            while IFS=$'\t' read -r file cmd; do
                case $file in (hyprland.lua) p=$W/hs ;; (quickshell.lua) p=$W/hq ;; (*) echo "     $file: $cmd"; continue ;; esac
                awk -F'\t' -v c="$cmd" '$1 == "bind" && $2 == c { f = 1 } END { exit !f }' "$p.cmds" || echo "     $file: $cmd"
            done)
        none "hyprland: every command bound was read and checked as text" "$unread"
    else
        fail "the keybinds probe didn't answer: $(head -c 300 "$W/probe.err")"
    fi

    # What it starts, as it loads and in its callbacks: each a command the
    # text checks read and checked, and nothing started another way.
    if env HOME=/nirvana-home lua "$ROOT/quickshell/tests/hypr-starts.lua" "$cfg" "$cfg/hyprland.lua" >"$W/starts.out" 2>"$W/starts.err" &&
        [[ $(tail -n 1 "$W/starts.out") == done ]]; then
        bad_starts=$(head -n -1 "$W/starts.out" | while IFS=$'\t' read -r kind file cmd; do
            cmd=${cmd/#\/nirvana-home\//\~/}
            case $kind in
                (start)
                    case $file in (hyprland.lua) p=$W/hs ;; (quickshell.lua) p=$W/hq ;; (*) echo "     $file: $cmd"; continue ;; esac
                    awk -F'\t' -v c="$cmd" '$1 == "start" && $2 == c { f = 1 } END { exit !f }' "$p.cmds" || echo "     $file: $cmd" ;;
                (other) echo "     $file: started another way: $cmd" ;;
                (*) echo "     $file: a callback failed: ${cmd:0:120}" ;;
            esac
        done)
        none "hyprland: every command started, as it loads or in callbacks, was read and checked as text" "$bad_starts"
        [[ $(grep -c '^start' "$W/starts.out") -ge 1 ]] && ok "hyprland: the shell is started ($(grep -c '^start' "$W/starts.out") command)" ||
            fail "hyprland: the config starts nothing (not even the shell)"
    else
        fail "the autostart run didn't finish: $(grep -m 1 '^error' "$W/starts.out" | cut -f3 | head -c 200)$(head -c 200 "$W/starts.err")"
    fi
fi

if need niri "niri validate on the niri starter"; then
    mkdir "$W/niri"
    cp "$NIRI_START" "$NIRI_SHELL" "$W/niri/"
    if out=$(niri validate -c "$W/niri/config.kdl" 2>&1); then
        ok "niri validate: the starter and the shell's key file"
    else
        fail "niri validate: $(tail -n 5 <<<"$out")"
    fi
fi

# ── Seeding: existing configs are never touched ─────────────────────────────
echo "## Seeding keeps existing configs"
awk '/^seed_dotfiles\(\) *\{/ { on = 1 } on { print } on && /^\}/ { exit }' "$INSTALLER" >"$W/seed.sh"
tail -n 1 "$W/seed.sh" | grep -qx '}' || cant "install.sh has no seed_dotfiles() as expected"
seed_run() { # HOME-DIR HYPR NIRI: run install.sh's seed_dotfiles() there
    env -i PATH="$PATH" bash -c '
        set -u
        info() { :; }
        source "$1"
        SRC_DIR=$2 CONFIG_HOME=$3 HYPR=$4 ON_HYPR=$4 NIRI=$5 ON_NIRI=$5
        seed_dotfiles' seed "$W/seed.sh" "$ROOT/quickshell" "$1" "$2" "$3"
}
seed() { # the same, as a check of its own: it must succeed
    local code
    seed_run "$@"
    code=$?
    if ((code)); then fail "seeding (${1##*/}, Hyprland $2, niri $3) exited $code"; else ok "seeding (${1##*/}, Hyprland $2, niri $3) succeeded"; fi
}
# A file's or link's own metadata (the link itself, not what it points to).
meta() { stat -c '%F %i %a %u %g %s %Y %N' -- "$1"; }
# kept PATH SAVED-COPY SAVED-META: the same bytes and the same metadata.
kept() { [[ -e $2 && $(meta "$1") == "$3" ]] && cmp -s -- "$1" "$2"; }
fingerprint() { (cd "$1" && find . \( -type f -o -type l \) -printf '%p %y %l %i %T@ %m %s\n' | sort && find . -type f -print0 | sort -z | xargs -0r sha256sum); }
D=$ROOT/dotfiles-defaults
S=$W/seed
mkdir -p "$S/empty" "$S/saved"

seed "$S/empty" 1 1
check "a new home gets the Hyprland starter" cmp -s "$D/hypr/hyprland.lua" "$S/empty/hypr/hyprland.lua"
check "a new home gets the niri starter" cmp -s "$D/niri/config.kdl" "$S/empty/niri/config.kdl"
before=$(fingerprint "$S/empty")
seed "$S/empty" 1 1
check "seeding again changes nothing" eval '[[ $(fingerprint "$S/empty") == "$before" ]]'

# Existing configs: a file ending in a newline, and a link to one that
# doesn't, both with old times and their own modes.
mkdir -p "$S/mine/hypr" "$S/mine/niri" "$S/elsewhere"
printf -- '-- mine\n' >"$S/mine/hypr/hyprland.lua"
printf '// mine, no newline at the end' >"$S/elsewhere/config.kdl"
ln -s "$S/elsewhere/config.kdl" "$S/mine/niri/config.kdl"
chmod 640 "$S/mine/hypr/hyprland.lua"
chmod 600 "$S/elsewhere/config.kdl"
touch -d '2020-01-01 00:00:00' "$S/mine/hypr/hyprland.lua" "$S/elsewhere/config.kdl"
touch -h -d '2020-01-01 00:00:00' "$S/mine/niri/config.kdl"
cp -p "$S/mine/hypr/hyprland.lua" "$S/saved/hyprland.lua"
cp -p "$S/elsewhere/config.kdl" "$S/saved/config.kdl"
hyprland_meta=$(meta "$S/mine/hypr/hyprland.lua")
link_meta=$(meta "$S/mine/niri/config.kdl")
link_to=$(readlink -- "$S/mine/niri/config.kdl")
target_meta=$(meta "$S/elsewhere/config.kdl")
seed "$S/mine" 1 1
check "an existing hyprland.lua keeps its bytes and metadata" kept "$S/mine/hypr/hyprland.lua" "$S/saved/hyprland.lua" "$hyprland_meta"
check "an existing config.kdl link is still the same link, to the same place" \
    eval '[[ -L $S/mine/niri/config.kdl && $(readlink -- "$S/mine/niri/config.kdl") == "$link_to" && $(meta "$S/mine/niri/config.kdl") == "$link_meta" ]]'
check "what it points to keeps its bytes and metadata" kept "$S/elsewhere/config.kdl" "$S/saved/config.kdl" "$target_meta"
files_in() { (cd "$1" && find . \( -type f -o -type l \) | sort); }
expected=$( { echo ./hypr/hyprland.lua; echo ./niri/config.kdl; (cd "$D" && find . -type f); } | sort -u)
check "only the missing files are added beside them" eval '[[ $(files_in "$S/mine") == "$expected" ]]'

mkdir -p "$S/conf/hypr"
printf '# hyprlang\n' >"$S/conf/hypr/hyprland.conf"
touch -d '2020-01-01 00:00:00' "$S/conf/hypr/hyprland.conf"
cp -p "$S/conf/hypr/hyprland.conf" "$S/saved/hyprland.conf"
conf_meta=$(meta "$S/conf/hypr/hyprland.conf")
seed "$S/conf" 1 0
check "no hyprland.lua beside an existing hyprland.conf (it would hide it)" eval '[[ ! -e $S/conf/hypr/hyprland.lua && ! -L $S/conf/hypr/hyprland.lua ]]'
check "the hyprland.conf keeps its bytes and metadata" kept "$S/conf/hypr/hyprland.conf" "$S/saved/hyprland.conf" "$conf_meta"
check "nothing of niri's when niri isn't set up" eval '[[ ! -e $S/conf/niri ]]'
mkdir -p "$S/nirionly"
seed "$S/nirionly" 0 1
check "nothing of Hyprland's when Hyprland isn't set up" eval '[[ ! -e $S/nirionly/hypr && -f $S/nirionly/niri/config.kdl ]]'

echo
if ((bad)); then echo "$n checks: some FAILED"; exit 1; fi
echo "$n checks: all passed"
