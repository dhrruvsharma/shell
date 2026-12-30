import QtQuick
import Quickshell
import Quickshell.Io

// A still picture of one window, on compositors that give those but no live
// ones (Compositor.canTakeStills). It's nothing until it's there, and stays
// so where it can't be had, so what's under it shows.
Image {
    id: still

    // The window's id, as Compositor.backend has it; "" for no picture.
    property string window: ""
    // How big the picture is of the window's own size.
    property real shrink: 0.5
    readonly property bool taken: still.status === Image.Ready

    // (a window can be in two places at once: the disc's popup, the picker)
    readonly property string _path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-still-" + still.window
        + "-" + Math.random().toString(36).slice(2, 8) + ".ppm"

    source: ""
    cache: false
    asynchronous: true
    smooth: true
    mipmap: true

    // Read into memory: it isn't left lying about.
    onStatusChanged: {
        if (still.status === Image.Ready || still.status === Image.Error)
            Quickshell.execDetached(["rm", "-f", String(still.source).replace(/^file:\/\//, "")]);
    }

    Process {
        running: still.window !== ""
        command: ["grim", "-T", still.window, "-s", String(still.shrink), "-t", "ppm", still._path]
        onExited: code => {
            if (code === 0)
                still.source = "file://" + still._path;
        }
    }
}
