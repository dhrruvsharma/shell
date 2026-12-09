pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services as Services

// Grabs every screen before a lock (or a preview) covers it, so its first
// frame can be identical to the desktop. Once the session is locked the
// compositor stops drawing the desktop, so this has to come first.
//
// Per screen: a ScreencopyView in an invisible 1x1 overlay, larger than its
// window on purpose (grabToImage renders the whole item offscreen, so nothing
// of it ever shows), then grabToImage. `finished` fires once every screen has
// a shot or `timeoutMs` has passed, whichever comes first.
//
// On niri grim takes them instead. A ScreencopyView binds the screen's
// wl_output a second time, niri tells every window of ours that it's on that
// one too, and Qt takes it for a screen of its own: the next window to leave
// the real one crashes us (Quickshell 0.3.2, Qt 6.12), which locking does.
Scope {
    id: cap

    property int timeoutMs: 400
    readonly property bool done: _done
    // screen name -> ItemGrabResult, or { url } from grim. Holding the result
    // keeps its url valid.
    property var shots: ({})
    property bool _done: false

    signal finished

    function urlFor(screen) {
        const result = screen ? shots[screen.name] : undefined;
        return result ? result.url : "";
    }

    function finish() {
        if (_done)
            return;
        _done = true;
        finished();
    }

    function _keep(name, result) {
        if (_done)
            return;
        const next = Object.assign({}, shots);
        next[name] = result;
        shots = next;
        if (Object.keys(next).length >= Quickshell.screens.length)
            finish();
    }

    Timer {
        interval: cap.timeoutMs
        running: true
        onTriggered: cap.finish()
    }

    // Into the runtime folder (in memory, ours only). What removes a picture
    // waits for its stdin to close: when this goes, or we quit or crash. It's
    // in the background as Quickshell kills the sh itself outright.
    Variants {
        model: Services.Compositor.isNiri ? Quickshell.screens : []

        Process {
            id: grim

            required property ShellScreen modelData
            readonly property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-capture-" + Date.now() + "-" + Math.floor(Math.random() * 1e9) + ".ppm"

            running: true
            stdinEnabled: true
            command: ["sh", "-c", "umask 077; exec 3<&0; (cat <&3; rm -f \"$2\") >/dev/null 2>&1 & grim -t ppm -o \"$1\" \"$2\" && echo ok; wait", "sh", modelData.name, file]
            stdout: SplitParser {
                onRead: line => {
                    if (line === "ok")
                        cap._keep(grim.modelData.name, { url: "file://" + grim.file });
                }
            }
        }
    }

    Variants {
        model: Services.Compositor.isNiri ? [] : Quickshell.screens

        PanelWindow {
            id: grabber

            required property ShellScreen modelData

            screen: modelData
            visible: !cap.done
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:lock-capture"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.left: true
            implicitWidth: 1
            implicitHeight: 1
            color: "transparent"
            mask: Region {}

            ScreencopyView {
                id: view
                width: grabber.modelData.width
                height: grabber.modelData.height
                captureSource: grabber.modelData
                onHasContentChanged: {
                    if (hasContent)
                        Qt.callLater(() => view.grabToImage(result => cap._keep(grabber.modelData.name, result)));
                }
            }
        }
    }
}
