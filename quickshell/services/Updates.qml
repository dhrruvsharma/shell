pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Pacman and AUR updates, through scripts/system-upgrade.
//
// Checking is passwordless and never touches the system's package database:
// `checkupdates` (pacman-contrib) for the repositories, and `yay -Qua` or
// `paru -Qua` for the AUR when one is installed. Each check ends as one of:
//   ok           updates are waiting (`repoUpdates`, `aurUpdates`)
//   none         nothing to update
//   unavailable  it can't check: the tool isn't installed
//   failed       the check went wrong (`repoError`, `aurError` say how);
//                anything that isn't clearly "nothing to update" is this
//
// Upgrading is only ever a full system upgrade (-Syu), when you ask for it,
// in your terminal: yay or paru as you (they ask for your password), or
// `sudo pacman -Syu` without them (`backend`; "none" if there's nothing to
// upgrade with). The list is checked again once that window closes, even if
// a check was under way just then.
//
// On Omarchy all of this is left to Omarchy (`managed`): nothing is checked
// or run, and the bar's widget is hidden.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/system-upgrade")

    // From the probe ("" until it has run).
    property bool probed: false
    property string managedBy: ""
    readonly property bool managed: root.managedBy !== ""
    property string aurHelper: ""
    // yay, paru, sudo-pacman, pacman (as root), or none.
    property string backend: ""
    readonly property bool canUpgrade: root.probed && !root.managed && root.backend !== "" && root.backend !== "none"
    property string terminal: ""

    property string repoStatus: "unknown"
    property string aurStatus: "unknown"
    property string repoError: ""
    property string aurError: ""
    property var repoUpdates: []
    property var aurUpdates: []
    readonly property var updates: root.repoUpdates.concat(root.aurUpdates)
    readonly property int count: root.updates.length

    // Taken together, for the bar and the panel: managed, checking, failed
    // (the repositories couldn't be checked), unavailable (they can't be),
    // partial (they could, the AUR couldn't: so not "up to date" even at 0),
    // ok (count says how many, 0 for none), or unknown before the first check.
    readonly property bool repoChecked: root.repoStatus === "ok" || root.repoStatus === "none"
    readonly property string status: root.managed ? "managed"
        : root.checking && root.lastChecked === 0 ? "checking"
        : root.repoStatus === "failed" ? "failed"
        : root.repoStatus === "unavailable" ? "unavailable"
        : root.repoChecked && root.aurStatus === "failed" ? "partial"
        : root.repoChecked ? "ok"
        : root.checking ? "checking" : "unknown"
    // Nothing waiting, for certain.
    readonly property bool upToDate: root.status === "ok" && root.count === 0

    property bool checking: false
    // Asked for while a check was running: one more, from scratch, after it.
    property bool _again: false
    property bool _repoDone: true
    property bool _aurDone: true
    property double lastChecked: 0

    // An upgrade window is open; and why the last one couldn't be opened.
    property bool upgrading: false
    property string launchError: ""
    // The last run's exit code, -1 for none yet.
    property int lastExitCode: -1

    function refresh() {
        if (!root.probed || root.managed)
            return;
        if (root.checking) {
            root._again = true;
            return;
        }
        root._again = false;
        root.checking = true;
        root._repoDone = false;
        root._aurDone = false;
        repoProc.running = true;
        aurProc.running = true;
    }

    // The one way to upgrade: everything, in a terminal.
    function updateAll() {
        if (!root.canUpgrade || root.upgrading)
            return;
        root.launchError = "";
        root.upgrading = true;
        root._sawRun = false;
        root._launchedAt = Date.now();
        launchProc.running = true;
    }

    // A check's output: updates, then "@@status ...", then "@@error ..." lines.
    // Read as strictly as it's written: one status line; with "ok", at least
    // one update and nothing else; with "none", nothing at all; and with
    // either, no errors. Anything else is "failed", never "up to date".
    function _read(text, aur) {
        const out = { status: "failed", error: "", updates: [] };
        const errors = [];
        const statuses = [];
        let odd = "";
        for (const raw of String(text).split("\n")) {
            const line = raw.trim();
            if (line.startsWith("@@status "))
                statuses.push(line.slice(9));
            else if (line.startsWith("@@error "))
                errors.push(line.slice(8));
            else if (line !== "") {
                const m = line.match(/^(\S+) (\S+) -> (\S+)( \[ignored\])?$/);
                if (m)
                    out.updates.push({ name: m[1], oldVer: m[2], newVer: m[3], aur: aur });
                else if (!odd)
                    odd = line;
            }
        }
        out.status = statuses.length === 1 ? statuses[0] : "failed";
        if (!["ok", "none", "unavailable", "failed"].includes(out.status))
            out.status = "failed";
        const listed = out.updates.length > 0 || odd !== "";
        if ((out.status === "ok" && (odd !== "" || out.updates.length === 0)) || (out.status === "none" && listed)) {
            out.status = "failed";
            errors.unshift(odd ? "unexpected output: " + odd.slice(0, 200) : "the check's answer didn't add up");
        } else if ((out.status === "ok" || out.status === "none") && errors.length > 0) {
            out.status = "failed"; // an answer and an error together: not an answer
        }
        if (out.status !== "ok")
            out.updates = [];
        // Notes from a check that went fine are kept out of the way.
        if (out.status !== "none" && out.status !== "ok")
            out.error = errors.slice(0, 3).join("\n");
        return out;
    }

    function _finish() {
        if (root._repoDone && root._aurDone) {
            root.checking = false;
            root.lastChecked = Date.now();
            if (root._again)
                root.refresh();
        }
    }

    // Every 30 minutes, and once after the probe.
    Timer {
        interval: 30 * 60 * 1000
        running: root.probed && !root.managed
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: probeProc
        running: true
        command: [root.script, "probe"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {};
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=");
                    if (i > 0)
                        v[line.slice(0, i)] = line.slice(i + 1);
                }
                root.managedBy = v.managed === "omarchy" ? "Omarchy" : "";
                root.aurHelper = v.aur ?? "";
                root.backend = v.backend ?? "none";
                root.terminal = v.terminal ?? "";
                root.probed = true;
                if (!root.managed) {
                    statusProc.running = true;
                    root.refresh();
                }
            }
        }
    }

    Process {
        id: repoProc
        command: [root.script, "check-repo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = root._read(text, false);
                root.repoStatus = r.status;
                root.repoError = r.error;
                root.repoUpdates = r.status === "ok" ? r.updates : [];
                root._repoDone = true;
                root._finish();
            }
        }
    }

    Process {
        id: aurProc
        command: [root.script, "check-aur"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = root._read(text, true);
                root.aurStatus = r.status;
                root.aurError = r.error;
                root.aurUpdates = r.status === "ok" ? r.updates : [];
                root._aurDone = true;
                root._finish();
            }
        }
    }

    // ── The upgrade window ───────────────────────────────────────────────────
    property bool _sawRun: false
    property double _launchedAt: 0

    Process {
        id: launchProc
        command: [root.script, "launch"]
        stderr: StdioCollector {
            id: launchErr
        }
        onExited: code => {
            if (code !== 0) {
                root.launchError = launchErr.text.trim() || "Couldn't open a terminal (code " + code + ")";
                root.upgrading = false;
            }
        }
    }

    // While a window is open, how it's doing: the window itself can't be
    // followed, as some terminals return at once.
    Timer {
        interval: 2000
        repeat: true
        running: root.upgrading
        onTriggered: statusProc.running = true
    }

    Process {
        id: statusProc
        command: [root.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = text.trim();
                if (s === "running") {
                    root._sawRun = true;
                    root.upgrading = true;
                    return;
                }
                if (!root.upgrading) {
                    // (the shell was restarted while one was starting: follow it)
                    if (s === "launching") {
                        root.upgrading = true;
                        root._sawRun = false;
                        root._launchedAt = Date.now();
                    }
                    return;
                }
                // Still starting (and never an end, even after "running"):
                // its token lapses by itself, which then shows as idle.
                if (s === "launching") {
                    root._launchedAt = Date.now();
                    return;
                }
                // (launch clears the last run's result, so "done" is this run's)
                if (root._sawRun || s.startsWith("done")) {
                    // Over (closed): check again.
                    root.upgrading = false;
                    const m = s.match(/^done (\d+)$/);
                    root.lastExitCode = m ? Number(m[1]) : -1;
                    root.refresh();
                } else if (Date.now() - root._launchedAt > 35000) {
                    root.upgrading = false;
                    root.launchError = "The terminal didn't start the upgrade.";
                }
            }
        }
    }
}
