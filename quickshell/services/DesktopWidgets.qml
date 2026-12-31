pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// Desktop widgets (modules/desktopwidgets): which are on and where they sit.
// A position is stored as a fraction of the free space on the screen
// (0 = left/top edge, 1 = right/bottom edge), so widgets stay on screen and
// keep their place across resolutions, with the name of the monitor it's on;
// without one, or while that monitor is away, a widget is on the first. The
// visualizer keeps its own settings
// (services/CavaWidget.qml); here it is only listed and switched.
//
// Settings: ~/.config/quickshell/desktopwidgets.json.
Singleton {
    id: root

    readonly property var widgets: [
        { id: "clock", name: "Clock", icon: "schedule", description: "The theme's own clock face", x: 0.03, y: 0.08 },
        { id: "music", name: "Music player", icon: "music_note", description: "Now playing, with controls", x: 0.97, y: 0.08 },
        { id: "sysmon", name: "System monitor", icon: "monitoring", description: "CPU, memory, temperature and disk", x: 0.97, y: 0.52 },
        { id: "quote", name: "Dad joke", icon: "sentiment_very_satisfied", description: "A fresh joke every ten minutes", x: 0.03, y: 0.98 },
        { id: "lyrics", name: "Lyrics", icon: "lyrics", description: "The line being sung, in step with Spotify", x: 0.5, y: 0.94 },
        { id: "cava", name: "Visualizer", icon: "graphic_eq", description: "Cava spectrum of what's playing" }
    ]

    readonly property var defaults: ({ clock: true, music: true, sysmon: true, quote: true, lyrics: true })

    function info(id) {
        return widgets.find(w => w.id === id);
    }

    function enabled(id) {
        if (id === "cava")
            return CavaWidget.enabled;
        const v = adapter.on[id];
        return v === undefined ? (defaults[id] ?? false) : v;
    }

    function setEnabled(id, on) {
        if (id === "cava") {
            CavaWidget.enabled = on;
            CavaWidget.save();
            return;
        }
        const next = Object.assign({}, adapter.on);
        next[id] = on;
        adapter.on = next;
    }

    function toggle(id) {
        setEnabled(id, !enabled(id));
    }

    // The widget being dragged: the others let the pointer through meanwhile,
    // or it would be dropped where it crosses one.
    property string dragged: ""

    // The monitor called `name`, else the first.
    function screenOf(name) {
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null;
    }

    // { x, y } fractions, and the monitor's name in `screen` once it has one.
    function pos(id) {
        const p = adapter.positions[id];
        const w = info(id);
        return p ? p : { x: w ? w.x : 0, y: w ? w.y : 0 };
    }

    // (without `screen` it stays on the monitor it's on)
    function setPos(id, x, y, screen) {
        const on = screen ?? adapter.positions[id]?.screen;
        const next = Object.assign({}, adapter.positions);
        next[id] = { x: Math.max(0, Math.min(1, x)), y: Math.max(0, Math.min(1, y)) };
        if (on)
            next[id].screen = on;
        adapter.positions = next;
    }

    function resetPositions() {
        adapter.positions = ({});
        CavaWidget.posX = 40;
        CavaWidget.posY = 880;
        CavaWidget.screen = "";
        CavaWidget.save();
    }

    // ── Dad jokes (the quote widget), fetched only while it's on ────────────
    property string joke: ""

    function refreshJoke() {
        jokeProc.running = true;
    }

    Timer {
        interval: 10 * 60 * 1000
        running: root.enabled("quote")
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshJoke()
    }

    Process {
        id: jokeProc
        command: ["curl", "-s", "-m", "10", "-H", "Accept: text/plain", "https://icanhazdadjoke.com/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (t)
                    root.joke = t;
            }
        }
    }

    // ── Settings ─────────────────────────────────────────────────────────────
    Timer {
        id: writeTimer
        interval: 150
        onTriggered: settingsFile.writeAdapter()
    }

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/desktopwidgets.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeTimer.restart()

        adapter: JsonAdapter {
            id: adapter
            property var on: ({})
            property var positions: ({})
        }
    }
}
