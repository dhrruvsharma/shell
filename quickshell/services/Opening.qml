pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// How things open: on hover or on a click, set in the customizer's book.
//   - the screen-edge strips: the launcher (left edge), the Notepad
//     (bottom) and the selected right-edge action;
//   - the bar's widgets' panels: the calendar (clock), the system panel
//     (CPU), the network panel (Wi-Fi, Bluetooth), the media panel (now
//     playing) and the updates panel. The gear and the memory widget open
//     their big panels on a click whatever this says.
//
// A panel opened by hover is a peek: it closes again a moment after the
// pointer has left it and what opened it, unless it's been clicked into
// (that keeps it, as a click on its widget does). The launcher, which takes
// the whole screen, stays until it's closed, as does the Notepad. A bar widget waits
// `barDelay` ms under the pointer first, so sweeping across the bar
// doesn't open everything on the way.
//
// Triggers report hover and clicks here, panels their hover and presses;
// shell.qml carries out `requested` and reports back what's open.
//
// Settings: ~/.config/quickshell/opening.json.
Singleton {
    id: root

    readonly property var edgeTargets: ["launcher", "notes", "github"]
    readonly property var barTargets: ["calendar", "system", "network", "bluetooth", "media", "updates"]

    // Bar popup dismissal (Omarchy test branch).
    // Weather remains click-only; don't add it to the configurable hover targets.
    readonly property var popupTargets: root.barTargets.concat(["weather", "sound", "notifications"])
    signal dismissRequested()

    // Monitor-aware bar popups (Omarchy test branch).
    // Latched by the shell when a popup opens, not when focus changes.
    property string popupMonitorName: ""
    property string _waitingMonitor: ""

    function _barArg(target, arg, monitorName) {
        return root.popupTargets.includes(target) && monitorName
            ? Object.assign({}, arg || {}, { monitorName: monitorName }) : arg;
    }

    function _triggerKey(target, monitorName) {
        return root.popupTargets.includes(target) && monitorName
            ? target + "@" + monitorName : target;
    }

    function _differentMonitor(target, arg) {
        return root.popupTargets.includes(target) && arg && arg.monitorName
            && root.popupMonitorName && arg.monitorName !== root.popupMonitorName;
    }

    // Identify the currently open popup for the bar's passive click observer.
    // A click that opens/switches a popup (or pins a peek) must not dismiss it.
    function barPopupKey() {
        const ids = root.popupTargets.filter(id => root.isOpen(id));
        const edge = root.openNow.edgeBarPopup || "";
        if (edge)
            ids.push("edge:" + edge);
        return ids.length ? ids.join("|") + "@" + root.popupMonitorName + (root.pinned ? ":pinned" : "") : "";
    }

    function cancelBarDwell() {
        if (root.popupTargets.includes(root._waiting)) {
            dwell.stop();
            root._waiting = "";
        }
    }

    function wantsPopupKeyboard(target) {
        // Preserve non-grabbing hover peeks; a clicked or pinned panel gets Esc.
        const sharedNetwork = (target === "network" || target === "bluetooth")
            && (root.peek === "network" || root.peek === "bluetooth");
        return root.pinned || (root.peek !== target && !sharedNetwork);
    }

    readonly property alias launcher: adapter.launcher
    readonly property alias notes: adapter.notes
    readonly property alias github: adapter.github

    // Configurable right-edge action (Omarchy test branch).
    // Keep the historical "github" target and mode for existing settings.
    readonly property var rightActions: [
        { id: "github", label: "GitHub & Timer" },
        { id: "clipboard", label: "Clipboard Manager" },
        { id: "notifications", label: "Notification Centre" },
        { id: "controlCenter", label: "Control Centre" },
        { id: "disabled", label: "Disabled" }
    ]
    readonly property string rightAction: root.rightActions.some(a => a.id === adapter.rightAction)
        ? adapter.rightAction : "github"
    readonly property string rightActionLabel: (root.rightActions.find(a => a.id === root.rightAction)?.label ?? "GitHub & Timer")

    function setRightAction(id) {
        if (root.rightActions.some(a => a.id === id))
            adapter.rightAction = id;
    }

    onRightActionChanged: {
        // Never let a GitHub peek's leave timer dismiss its replacement.
        if (root.peek === "github") {
            root.peek = "";
            root.pinned = false;
            leaveTimer.stop();
        }
        if (root._trigger && root._trigger.github)
            root._trigger = root._set(root._trigger, "github", false);
    }
    readonly property alias bar: adapter.bar
    readonly property int barDelay: Math.max(0, Math.min(1500, adapter.barDelay))
    readonly property alias closeOnLeave: adapter.closeOnLeave
    readonly property int closeDelay: Math.max(150, Math.min(3000, adapter.closeDelay))

    // open | close | toggle; `arg` is the trigger's (where the clock sits).
    signal requested(string target, string action, var arg)

    function mode(target) {
        if (root.barTargets.includes(target))
            return adapter.bar;
        return ({ launcher: adapter.launcher, notes: adapter.notes, github: adapter.github })[target] ?? "click";
    }

    function hovers(target) {
        return root.mode(target) === "hover";
    }

    function setMode(target, mode) {
        if (mode !== "hover" && mode !== "click")
            return;
        if (target === "bar")
            adapter.bar = mode;
        else if (target === "launcher")
            adapter.launcher = mode;
        else if (target === "notes")
            adapter.notes = mode;
        else if (target === "github")
            adapter.github = mode;
    }

    function setBarDelay(ms) {
        adapter.barDelay = Math.round(Math.max(0, Math.min(1500, ms)));
    }

    function setCloseOnLeave(on) {
        adapter.closeOnLeave = on;
    }

    function setCloseDelay(ms) {
        adapter.closeDelay = Math.round(Math.max(150, Math.min(3000, ms)));
    }

    function reset() {
        adapter.launcher = "hover";
        adapter.notes = "click";
        adapter.github = "hover";
        root.setRightAction("github");
        adapter.bar = "click";
        adapter.barDelay = 300;
        adapter.closeOnLeave = true;
        adapter.closeDelay = 600;
    }

    // ── Peeking ──────────────────────────────────────────────────────────────
    // What hover opened (closes again on leaving), and whether a click has
    // kept it.
    property string peek: ""
    property bool pinned: false
    // What's open, as shell.qml reports it.
    property var openNow: ({})
    property var _trigger: ({})
    property var _panel: ({})
    property string _waiting: ""
    property var _waitingArg: null

    function _set(map, key, on) {
        const next = Object.assign({}, map);
        next[key] = on;
        return next;
    }

    function _over(target) {
        return root._trigger[root._triggerKey(target, root.popupMonitorName)] === true
            || root._trigger[target] === true || root._panel[target] === true
            // Wi-Fi and Bluetooth share the network panel.
            || (target === "network" || target === "bluetooth") && (root._panel.network === true || root._panel.bluetooth === true);
    }

    function isOpen(target) {
        return root.openNow[target] === true;
    }

    // The pointer reached a trigger (an edge strip or a bar widget).
    function entered(target, arg, monitorName) {
        if (target === "github" && root.rightAction === "disabled")
            return;
        arg = root._barArg(target, arg, monitorName);
        root._trigger = root._set(root._trigger, root._triggerKey(target, monitorName), true);
        leaveTimer.stop();
        if (!root.hovers(target))
            return;
        if (root.edgeTargets.includes(target)) {
            root._peekAt(target, arg);
        } else {
            root._waiting = target;
            root._waitingArg = arg;
            root._waitingMonitor = monitorName || "";
            dwell.interval = Math.max(1, root.barDelay);
            dwell.restart();
        }
    }

    function left(target, monitorName) {
        root._trigger = root._set(root._trigger, root._triggerKey(target, monitorName), false);
        if (root._waiting === target && root._waitingMonitor === (monitorName || "")) {
            dwell.stop();
            root._waiting = "";
        }
        root._checkLeave();
    }

    function clicked(target, arg, monitorName) {
        if (target === "github" && root.rightAction === "disabled")
            return;
        arg = root._barArg(target, arg, monitorName);
        dwell.stop();
        root._waiting = "";
        // A click on the same widget elsewhere moves it, rather than
        // toggling the popup off on the first output.
        if (root.isOpen(target) && root._differentMonitor(target, arg)) {
            root.peek = "";
            root.pinned = false;
            leaveTimer.stop();
            root.requested(target, "open", arg);
            return;
        }
        if (root.peek === target && !root.pinned && root.isOpen(target)) {
            // A click on what's peeking keeps it.
            root.pinned = true;
            return;
        }
        if (root.peek === target) {
            root.peek = "";
            root.pinned = false;
        }
        root.requested(target, "toggle", arg);
    }

    function panelHovered(target, on) {
        root._panel = root._set(root._panel, target, on);
        if (on)
            leaveTimer.stop();
        else
            root._checkLeave();
    }

    // A press inside a panel keeps a peek open.
    function panelPressed(target) {
        if (root.peek === target || (target === "network" || target === "bluetooth") && (root.peek === "network" || root.peek === "bluetooth"))
            root.pinned = true;
    }

    // shell.qml: what's open now ({ target: bool }).
    function report(states) {
        root.openNow = states;
        if (root.peek && !states[root.peek]) {
            root.peek = "";
            root.pinned = false;
            leaveTimer.stop();
        }
    }

    function _peekAt(target, arg) {
        if (target === "github" && root.rightAction === "disabled")
            return;
        if (root.isOpen(target)) {
            // Do not relocate a clicked/pinned panel merely by hovering.
            if (!root._differentMonitor(target, arg) || root.peek !== target || root.pinned)
                return;
            root.requested(target, "open", arg);
            return;
        }
        // One peek at a time.
        if (root.peek && root.peek !== target && !root.pinned)
            root.requested(root.peek, "close", null);
        // Notepad edge trigger (Omarchy test branch).
        // The launcher, Notepad and alternative right-edge panels stay
        // open until explicitly dismissed. GitHub retains its original peek.
        if (target === "launcher" || target === "notes"
                || (target === "github" && root.rightAction !== "github")) {
            root.peek = "";
            root.pinned = false;
        } else {
            root.peek = target;
            root.pinned = false;
        }
        root.requested(target, "open", arg);
    }

    function _checkLeave() {
        if (!root.peek || root.pinned || !adapter.closeOnLeave || root._over(root.peek))
            return;
        leaveTimer.restart();
    }

    Timer {
        id: dwell
        onTriggered: {
            const t = root._waiting;
            root._waiting = "";
            if (t && root._trigger[root._triggerKey(t, root._waitingMonitor)] === true)
                root._peekAt(t, root._waitingArg);
        }
    }

    Timer {
        id: leaveTimer
        interval: root.closeDelay
        onTriggered: {
            if (root.peek && !root.pinned && !root._over(root.peek)) {
                const t = root.peek;
                root.peek = "";
                root.requested(t, "close", null);
            }
        }
    }

    // ── Settings file ────────────────────────────────────────────────────────
    property double _quietUntil: 0

    Timer {
        id: writeTimer
        interval: 150
        onTriggered: {
            root._quietUntil = Date.now() + 600;
            settingsFile.writeAdapter();
        }
    }

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/opening.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root._quietUntil)
                reload();
        }
        onAdapterUpdated: writeTimer.restart()

        adapter: JsonAdapter {
            id: adapter
            property string launcher: "hover"
            property string notes: "click"
            property string github: "hover"
            property string rightAction: "github"
            property string bar: "click"
            property int barDelay: 300
            property bool closeOnLeave: true
            property int closeDelay: 600
        }
    }
}
