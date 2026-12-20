pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shared home output (Omarchy test branch).
// Preferred home display (Omarchy test branch).
// Keep one home screen for the shared panels, Edge Line, Companion and
// traditional edge triggers. Keyboard focus and bar clicks do not move it.
Singleton {
    id: root

    readonly property var outputs: Quickshell.screens
    // An empty preference means Automatic, not "no display".
    readonly property string preferredName: settings.preferredName

    // Only a live output is returned. Remember the last chosen connector
    // in memory to keep a fallback stable when other screens appear.
    property string _lastName: ""

    function pickScreen(screens, preferred, last) {
        const explicit = preferred ? screens.find(s => s.name === preferred) : null;
        if (explicit)
            return explicit;

        const internal = screens.find(s => /^(eDP|LVDS|DSI)(-|$)/i.test(s.name));
        const previous = last ? screens.find(s => s.name === last) : null;

        if (!preferred)
            return internal || previous || screens[0] || null;

        // An unavailable explicit preference is NOT cleared. Stay on the
        // live fallback until the requested connector returns or this
        // fallback disappears, regardless of unrelated hotplug events.
        return previous || internal || screens[0] || null;
    }

    readonly property var screen: root.pickScreen(root.outputs, root.preferredName, root._lastName)
    readonly property string name: root.screen ? root.screen.name : ""
    readonly property bool usingFallback: root.preferredName !== "" && root.name !== root.preferredName

    function rememberHome() {
        if (root.name && root._lastName !== root.name)
            root._lastName = root.name;
    }

    // Remember after the screen binding settles, rather than writing to one
    // of its dependencies during its own evaluation.
    onNameChanged: Qt.callLater(root.rememberHome)
    Component.onCompleted: Qt.callLater(root.rememberHome)

    function setPreferred(name) {
        const next = String(name || "");
        // Allow Automatic, a connected output, or the already saved
        // (possibly disconnected) output. Guard against accidental typos.
        if (next && next !== root.preferredName
            && !root.outputs.some(s => s.name === next))
            return false;
        if (settings.preferredName !== next)
            settings.preferredName = next;
        return true;
    }

    function reset() {
        return root.setPreferred("");
    }

    // Same configuration mechanism as Opening and BarSettings. The
    // preference is saved in the shell's own isolated configuration, not
    // in the compositor's monitor settings.
    property double _quietUntil: 0

    Timer {
        id: writeTimer
        interval: 150
        onTriggered: {
            root._quietUntil = Date.now() + 600;
            preferencesFile.writeAdapter();
        }
    }

    FileView {
        id: preferencesFile
        path: Quickshell.env("HOME") + "/.config/quickshell/homeoutput.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root._quietUntil)
                reload();
        }
        onAdapterUpdated: writeTimer.restart()

        adapter: JsonAdapter {
            id: settings
            property string preferredName: ""
        }
    }
}
