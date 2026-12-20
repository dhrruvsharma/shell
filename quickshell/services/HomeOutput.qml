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

    // Adaptive edge triggers (Omarchy test branch).
    // QML/layer-shell use device-independent coordinates. Compare actual
    // output rectangles, not raw mode resolutions from the compositor.
    readonly property string edgeMode: ["original", "comfortable", "adaptive"].includes(settings.edgeMode)
        ? settings.edgeMode : "original"

    function setEdgeMode(mode) {
        if (!["original", "comfortable", "adaptive"].includes(mode))
            return false;
        if (settings.edgeMode !== mode)
            settings.edgeMode = mode;
        return true;
    }

    function hasSharedEdge(home, screens, edge) {
        if (!home || !Number.isFinite(home.x) || !Number.isFinite(home.y)
            || !(home.width > 0) || !(home.height > 0))
            return false;
        const x1 = home.x, x2 = home.x + home.width;
        const y1 = home.y, y2 = home.y + home.height;
        // Tolerate one logical pixel of rounding at fractional scale.
        const near = (a, b) => Math.abs(a - b) <= 1;
        for (const other of screens) {
            if (!other || other.name === home.name
                || !Number.isFinite(other.x) || !Number.isFinite(other.y)
                || !(other.width > 0) || !(other.height > 0))
                continue;
            const ox1 = other.x, ox2 = other.x + other.width;
            const oy1 = other.y, oy2 = other.y + other.height;
            // Positive overlap only: a corner touch is not a shared edge.
            const overlapX = Math.min(x2, ox2) > Math.max(x1, ox1);
            const overlapY = Math.min(y2, oy2) > Math.max(y1, oy1);
            if ((edge === "left" && near(x1, ox2) && overlapY)
                || (edge === "right" && near(x2, ox1) && overlapY)
                || (edge === "top" && near(y1, oy2) && overlapX)
                || (edge === "bottom" && near(y2, oy1) && overlapX))
                return true;
        }
        return false;
    }

    // Recompute on output movement, scale, rotation, add/remove, and a
    // change of the selected home output. Don't latch stale coordinates.
    readonly property var sharedEdges: ({
        left: root.hasSharedEdge(root.screen, root.outputs, "left"),
        right: root.hasSharedEdge(root.screen, root.outputs, "right"),
        top: root.hasSharedEdge(root.screen, root.outputs, "top"),
        bottom: root.hasSharedEdge(root.screen, root.outputs, "bottom")
    })

    function edgeThickness(edge, overBar) {
        // The bar's mouse mask intentionally reserves only its outermost
        // two pixels. Keep that contract instead of stealing widget clicks.
        if (overBar || root.edgeMode === "original")
            return 2;
        if (root.edgeMode === "comfortable")
            return 10;
        return root.sharedEdges[edge] === true ? 10 : 2;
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
            property string edgeMode: "original"
        }
    }
}
