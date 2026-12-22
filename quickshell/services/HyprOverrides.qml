// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland as Hypr

// The one place the look set at runtime goes into Hyprland, and the only one
// that reloads its config for it. DesktopTheme (a theme's windows and screen
// shader) and WindowLook (the book's Windows chapter) don't run hyprctl for
// it themselves: each says what it wants in force now (hyprOverrides(): `keys`
// that name it, and the Lua that sets it) and calls request().
//
// Hyprland can't drop a single override, only all of them, by reloading its
// config. So a run always sends everything that's wanted, after a reload if
// something in force no longer is:
//   - one run at a time; requests made meanwhile are taken together in one
//     more run after it, made from how things are by then;
//   - any reload, ours or not, is answered by sending what's wanted once
//     more. That reloads nothing, so it settles, and whichever order reloads
//     and their events come in, what's wanted is sent after the last one.
// With nothing wanted and nothing in force, nothing is ever run.
//
// (The panorama's binds and swipe are its own, services/Panorama; it reloads
// when it's turned off, and that is answered here like any other reload.)
Singleton {
    id: root

    // The keys that may be in force: only a run that reloaded and succeeded
    // takes any off, so none is forgotten.
    property var _live: []
    // The run under way: { keys, theme, reload }, or null.
    property var _run: null
    property bool _again: false
    property int _failures: 0

    property string lastError: ""

    // A run is over, and Hyprland's options may have changed.
    signal settled

    function request() {
        root._failures = 0;
        root._queue();
    }

    function _queue() {
        if (root._run)
            root._again = true;
        else
            gather.restart();
    }

    function _start() {
        if (root._run) {
            root._again = true;
            return;
        }
        if (!Compositor.canSetOptions)
            return;
        const theme = DesktopTheme.hyprOverrides();
        // Not read yet; it asks again when it has been.
        if (!theme)
            return;
        const look = WindowLook.hyprOverrides();
        const keys = theme.keys.concat(look.keys);
        const reload = theme.leftover || root._live.some(k => !keys.includes(k));
        const lua = [theme.lua, look.lua].filter(s => s !== "").join(" ");
        if (!reload && lua === "")
            return;
        root._run = { keys: keys, theme: theme.theme, reload: reload };
        root._live = root._live.concat(keys.filter(k => !root._live.includes(k)));
        hyprctl.exec(["sh", "-c",
            "if [ -n \"$1\" ]; then timeout 5 hyprctl reload >/dev/null || exit 1; fi; "
            + "[ -z \"$2\" ] || timeout 5 hyprctl eval \"$2\"",
            "sh", reload ? "reload" : "", lua]);
    }

    function _finish(code) {
        const run = root._run;
        root._run = null;
        if (!run)
            return;
        if (code === 0) {
            root._failures = 0;
            if (run.reload)
                root._live = run.keys;
            DesktopTheme.noteApplied(run.theme);
        } else {
            root._failures += 1;
            console.warn("hyprland overrides: hyprctl failed (" + code + ")");
        }
        root.settled();
        if (root._again) {
            root._again = false;
            gather.restart();
        } else if (code !== 0 && root._failures < 3) {
            retry.restart();
        }
    }

    // Changes made together (and a slider being dragged) are one run.
    Timer {
        id: gather
        interval: 70
        onTriggered: root._start()
    }

    Timer {
        id: retry
        interval: 1500
        onTriggered: root._start()
    }

    Connections {
        target: Hypr.Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root._queue();
        }
    }

    Process {
        id: hyprctl
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                root.lastError = out.startsWith("error") ? out : "";
                if (root.lastError)
                    console.warn("hyprland overrides:", root.lastError);
            }
        }
        onExited: code => root._finish(code)
    }
}
