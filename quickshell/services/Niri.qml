pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// niri, over its IPC socket ($NIRI_SOCKET): its workspaces, windows and
// keyboard layouts, kept current by its event stream, and its actions. The
// rest of the shell goes through services/Compositor, which gives the others'
// the same way; this is only made when niri is running.
//
// niri numbers the workspaces of each screen by themselves, from 1, and
// always keeps an empty one at the end. The shell's workspace numbers are
// those of the focused screen (`spaces`).
//
// The lists hold only what the shell lays out by, and change only when that
// does: titles change all the time (a terminal's spinner), and would rebuild
// every view of the windows. Titles are asked for one at a time (titleOf).
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""

    // [{ id, idx, name, output, active, focused }], by screen and number
    property var workspaces: []
    // [{ id, appId, pid, workspace (its id), floating, column, row, width,
    //    height, x, y }], in the order they're laid out; x and y only for
    // floating ones
    property var windows: []
    property var focusedWindow: null // its id
    property string focusedTitle: ""
    property string focusedAppId: ""
    property var layoutNames: []
    property int layoutIndex: 0
    property bool overviewOpen: false

    readonly property string focusedOutput: root.workspaces.find(w => w.focused)?.output ?? ""
    readonly property var spaces: root.workspaces.filter(w => w.output === root.focusedOutput)
    readonly property int focusedIdx: root.spaces.find(w => w.focused)?.idx ?? 1
    readonly property string layoutName: root.layoutNames[root.layoutIndex] ?? ""

    // niri read its config again.
    signal configLoaded(bool failed)

    function windowsOn(idx) {
        const ws = root.spaces.find(w => w.idx === idx);
        return ws ? root.windows.filter(w => w.workspace === ws.id) : [];
    }

    // The windows on the workspace a screen is showing.
    function windowsShownOn(output) {
        const ws = root.workspaces.find(w => w.output === output && w.active);
        return ws ? root.windows.filter(w => w.workspace === ws.id) : [];
    }

    function titleOf(id) {
        return root._windows[id]?.title ?? "";
    }

    // The windows, the one focused last first.
    function byFocus() {
        const at = id => {
            const t = root._windows[id]?.focus_timestamp;
            return t ? t.secs + t.nanos / 1e9 : 0;
        };
        return root.windows.slice().sort((a, b) => at(b.id) - at(a.id));
    }

    // Tiled windows leave nothing of a screen showing but the gaps: columns
    // enough to fill it.
    function covers(screen) {
        if (root.overviewOpen)
            return false;
        const columns = {};
        for (const w of root.windowsShownOn(screen.name)) {
            if (!w.floating)
                columns[w.column] = Math.max(columns[w.column] ?? 0, w.width);
        }
        return Object.values(columns).reduce((a, b) => a + b, 0) >= screen.width * 0.9;
    }

    // ── Actions ──────────────────────────────────────────────────────────────
    function action(name, args) {
        const a = {};
        a[name] = args ?? {};
        root.request({ Action: a });
    }

    function focusWorkspace(idx) {
        root.action("FocusWorkspace", { reference: { Index: Math.max(1, Math.min(255, Math.round(idx))) } });
    }

    function focusWindow(id) {
        root.action("FocusWindow", { id: Number(id) });
    }

    function toggleOverview() {
        root.action("ToggleOverview");
    }

    function openOverview() {
        root.action("OpenOverview");
    }

    function closeOverview() {
        root.action("CloseOverview");
    }

    function showHotkeys() {
        root.action("ShowHotkeyOverlay");
    }

    // `answer` gets the namespaces of the layer surfaces.
    function layerNames(answer) {
        root.request("Layers", r => answer((r?.Layers ?? []).map(l => l.namespace)));
    }

    // Sends a request; `answer` gets what it gives back (not for actions).
    function request(req, answer) {
        root._queue.push({ text: JSON.stringify(req) + "\n", answer: answer ?? null });
        root._send();
    }

    // Asked and not answered yet; not sent yet.
    property var _asked: []
    property var _queue: []

    function _send() {
        if (!requests.connected) {
            requests.connected = true;
            return; // onConnectionStateChanged comes back here
        }
        while (root._queue.length > 0) {
            const r = root._queue.shift();
            root._asked.push(r);
            requests.write(r.text);
        }
        requests.flush();
    }

    Socket {
        id: requests
        path: root.socketPath
        onConnectionStateChanged: {
            if (connected)
                root._send();
            else
                root._asked = [];
        }
        parser: SplitParser {
            onRead: line => {
                const r = root._asked.shift();
                let reply;
                try {
                    reply = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (reply.Err !== undefined)
                    console.warn("niri:", reply.Err, "for", r?.text.trim());
                else if (r?.answer)
                    r.answer(reply.Ok);
            }
        }
    }

    // ── Events ───────────────────────────────────────────────────────────────
    Socket {
        id: events
        path: root.socketPath
        connected: root.socketPath !== ""
        onConnectionStateChanged: {
            if (connected) {
                write("\"EventStream\"\n");
                flush();
            } else {
                retry.restart();
            }
        }
        parser: SplitParser {
            onRead: line => {
                let e;
                try {
                    e = JSON.parse(line);
                } catch (err) {
                    console.warn("niri: couldn't read an event:", line);
                    return;
                }
                for (const name in e)
                    root._onEvent(name, e[name]);
            }
        }
    }

    Timer {
        id: retry
        interval: 2000
        onTriggered: events.connected = true
    }

    // As niri gives them, by id.
    property var _windows: ({})
    property var _workspaces: ({})

    function _onEvent(name, e) {
        switch (name) {
        case "WorkspacesChanged":
            root._workspaces = {};
            for (const w of e.workspaces)
                root._workspaces[w.id] = w;
            break;
        case "WorkspaceActivated": {
            const now = root._workspaces[e.id];
            if (!now)
                return;
            for (const id in root._workspaces) {
                const w = root._workspaces[id];
                if (w.output === now.output)
                    w.is_active = w.id === e.id;
                if (e.focused)
                    w.is_focused = w.id === e.id;
            }
            break;
        }
        case "WindowsChanged":
            root._windows = {};
            for (const w of e.windows)
                root._windows[w.id] = w;
            root._focus(e.windows.find(w => w.is_focused)?.id ?? null);
            break;
        case "WindowOpenedOrChanged":
            root._windows[e.window.id] = e.window;
            if (e.window.is_focused)
                root._focus(e.window.id);
            break;
        case "WindowClosed":
            delete root._windows[e.id];
            if (root.focusedWindow === e.id)
                root._focus(null);
            break;
        case "WindowFocusChanged":
            root._focus(e.id);
            return;
        case "WindowFocusTimestampChanged":
            if (root._windows[e.id])
                root._windows[e.id].focus_timestamp = e.focus_timestamp;
            return;
        case "WindowLayoutsChanged":
            for (const [id, layout] of e.changes) {
                if (root._windows[id])
                    root._windows[id].layout = layout;
            }
            break;
        case "KeyboardLayoutsChanged":
            root.layoutNames = e.keyboard_layouts.names;
            root.layoutIndex = e.keyboard_layouts.current_idx;
            return;
        case "KeyboardLayoutSwitched":
            root.layoutIndex = e.idx;
            return;
        case "OverviewOpenedOrClosed":
            root.overviewOpen = e.is_open;
            return;
        case "ConfigLoaded":
            root.configLoaded(e.failed);
            return;
        default:
            return;
        }
        // Several come at once (a window opening on a new workspace).
        Qt.callLater(root._publish);
    }

    function _focus(id) {
        root.focusedWindow = id;
        root.focusedTitle = root._windows[id]?.title ?? "";
        root.focusedAppId = root._windows[id]?.app_id ?? "";
    }

    property string _wsWas: ""
    property string _winWas: ""

    function _publish() {
        const ws = Object.values(root._workspaces).map(w => ({
            id: w.id, idx: w.idx, name: w.name ?? "", output: w.output ?? "",
            active: w.is_active, focused: w.is_focused
        })).sort((a, b) => a.output === b.output ? a.idx - b.idx : a.output < b.output ? -1 : 1);
        const wsNow = JSON.stringify(ws);
        if (wsNow !== root._wsWas) {
            root._wsWas = wsNow;
            root.workspaces = ws;
        }

        // Floating ones after the tiled, which go by column, then row.
        const win = Object.values(root._windows).map(w => {
            const at = w.layout?.pos_in_scrolling_layout;
            const pos = w.layout?.tile_pos_in_workspace_view;
            const size = w.layout?.tile_size ?? [0, 0];
            return {
                id: w.id, appId: w.app_id ?? "", pid: w.pid ?? 0, workspace: w.workspace_id,
                floating: w.is_floating, column: at ? at[0] : 0, row: at ? at[1] : 0,
                width: Math.round(size[0]), height: Math.round(size[1]),
                x: pos ? Math.round(pos[0]) : 0, y: pos ? Math.round(pos[1]) : 0
            };
        }).sort((a, b) => a.floating !== b.floating ? (a.floating ? 1 : -1)
            : a.column - b.column || a.row - b.row || a.id - b.id);
        const winNow = JSON.stringify(win);
        if (winNow !== root._winWas) {
            root._winWas = winNow;
            root.windows = win;
        }
    }
}
