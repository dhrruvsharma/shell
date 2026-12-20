pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Isolated clipboard history (Omarchy test branch).
// Use the same HOME/XDG environment as ClipboardManager.qml. The shell
// starts this singleton once, not once per screen or per opened panel.
Singleton {
    id: root

    readonly property string riceHome: Quickshell.env("HOME")
    readonly property string realHome: Quickshell.env("RICE_REAL_HOME")
    readonly property bool inRice: realHome !== "" &&
        riceHome === realHome + "/rice-test-home" &&
        Quickshell.env("XDG_CACHE_HOME") === riceHome + "/.cache" &&
        Quickshell.env("XDG_CONFIG_HOME") === riceHome + "/.config"

    readonly property bool historyEnabled: settings.historyEnabled
    property bool started: false
    readonly property bool collecting: inRice && started && historyEnabled
    readonly property bool textRunning: textWatch.running
    readonly property bool imageRunning: imageWatch.running

    // Pass clipboard bytes directly from wl-paste to cliphist. Do not
    // record data marked sensitive, empty selections, or unknown states.
    // Not all applications label passwords or tokens as sensitive.
    readonly property string storeCommand: 'umask 077; if [ "$CLIPBOARD_STATE" = data ]; then exec /usr/bin/cliphist store; fi; exit 0'

    function start() {
        if (root.inRice)
            root.started = true;
    }

    function setEnabled(on) {
        if (!root.inRice)
            return false;
        if (settings.historyEnabled !== !!on) {
            settings.historyEnabled = !!on;
            preferencesFile.writeAdapter();
        }
        return true;
    }

    onCollectingChanged: {
        if (root.collecting) {
            textWatch.running = true;
            imageWatch.running = true;
        } else {
            textRetry.stop();
            imageRetry.stop();
            textWatch.running = false;
            imageWatch.running = false;
        }
    }

    // Non-detached children are stopped with Quickshell. Retry unexpected
    // exits with a delay, not a tight loop. The rice unit also stops its
    // process group on shutdown.
    Process {
        id: textWatch
        command: ["/usr/bin/wl-paste", "--type", "text", "--watch", "/bin/sh", "-c", root.storeCommand]
        onExited: if (root.collecting) textRetry.restart()
    }

    Process {
        id: imageWatch
        command: ["/usr/bin/wl-paste", "--type", "image", "--watch", "/bin/sh", "-c", root.storeCommand]
        onExited: if (root.collecting) imageRetry.restart()
    }

    Timer {
        id: textRetry
        interval: 5000
        onTriggered: if (root.collecting && !textWatch.running) textWatch.running = true
    }

    Timer {
        id: imageRetry
        interval: 5000
        onTriggered: if (root.collecting && !imageWatch.running) imageWatch.running = true
    }

    FileView {
        id: preferencesFile
        path: root.inRice ? root.riceHome + "/.config/quickshell/clipboardhistory.json" : ""
        blockLoading: true
        printErrors: false

        adapter: JsonAdapter {
            id: settings
            property bool historyEnabled: true
        }
    }
}
