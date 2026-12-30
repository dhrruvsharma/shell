pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Umbriel, over its IPC socket ($UMBRIEL_SOCKET): its workspaces, windows
// and keyboard layouts, kept current by its event stream; its actions; and
// its options, which it takes while it runs. The rest of the shell goes
// through services/Compositor, which gives the others' the same way; this is
// only made when Umbriel is running.
//
// Umbriel numbers the workspaces of each screen by themselves, from 1, and
// always keeps an empty one at the end, as niri does. The lists are shaped
// as services/Niri shapes them, so that either can be Compositor.backend:
// they hold only what the shell lays out by, and change only when that does.
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("UMBRIEL_SOCKET")
        || Quickshell.env("XDG_RUNTIME_DIR") + "/umbriel-" + Quickshell.env("WAYLAND_DISPLAY") + ".sock"

    // [{ id, idx, name, output, active, focused }], by screen and number
    property var workspaces: []
    // [{ id, appId, pid, workspace (its id), floating, column, row, width,
    //    height, x, y }], in the order they're laid out; x and y (from the
    // screen's corner) only for floating ones
    property var windows: []
    // The window with the keyboard; while a panel has it, the one it goes
    // back to.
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
        return root._windows.find(w => w.id === id)?.title ?? "";
    }

    // The windows, the one focused last first (as Umbriel lists them).
    function byFocus() {
        const at = {};
        root._windows.forEach((w, i) => at[w.id] = i);
        return root.windows.slice().sort((a, b) => at[a.id] - at[b.id]);
    }

    // Tiled windows leave nothing of a screen showing but the gaps.
    function covers(screen) {
        return !root.overviewOpen && root._covered.split("\n").includes(screen.name);
    }

    // ── Actions ──────────────────────────────────────────────────────────────
    function action(name, args) {
        root.request(Object.assign({ cmd: "action", action: name }, args ?? {}));
    }

    function focusWorkspace(idx) {
        root.action("workspace-switch", { workspace: Math.max(1, Math.min(64, Math.round(idx))) });
    }

    function focusWindow(id) {
        root.action("window-focus", { window: String(id) });
    }

    function toggleOverview() {
        root.action("overview-toggle");
    }

    function openOverview() {
        root.action("overview-open");
    }

    function closeOverview() {
        root.action("overview-close");
    }

    function showHotkeys() {
        root.action("cheatsheet-toggle");
    }

    // `answer` gets the namespaces of the layer surfaces.
    function layerNames(answer) {
        root.request({ cmd: "layers" }, list => answer(list.map(l => l.namespace)));
    }

    // Sends a request; `answer` gets what it gives back, `refused` why it
    // wouldn't. Umbriel closes the connection after each answer, so they go
    // one after the other, each on its own.
    function request(req, answer, refused) {
        root._queue.push({ text: JSON.stringify(req) + "\n", answer: answer ?? null, refused: refused ?? null, does: req.cmd === "action", again: false });
        root._next();
    }

    property var _queue: []
    property var _asked: null

    function _next() {
        if (root._asked || root._queue.length === 0)
            return;
        root._asked = root._queue.shift();
        requests.active = true;
    }

    function _answered(r, line) {
        // A connection closing after its answer has nothing to add.
        if (!r || r !== root._asked)
            return;
        root._asked = null;
        requests.active = false;
        // The next one first: an answer may well ask again.
        Qt.callLater(root._next);
        let reply;
        try {
            reply = JSON.parse(line);
        } catch (e) {
            // Once more, unless it may have done something already.
            if (!r.again && !r.does) {
                r.again = true;
                root._queue.unshift(r);
                return;
            }
            reply = { err: "no answer" };
        }
        if (reply.err === undefined) {
            if (r.answer)
                r.answer(reply.ok);
        } else if (r.refused) {
            r.refused(reply.err);
        } else {
            console.warn("umbriel:", reply.err, "for", r.text.trim());
        }
    }

    // A connection for the request at hand, made anew for each.
    LazyLoader {
        id: requests

        Socket {
            id: connection
            property var mine: null

            path: root.socketPath
            connected: true
            onConnectionStateChanged: {
                if (connected) {
                    mine = root._asked;
                    write(mine?.text ?? "\n");
                    flush();
                } else {
                    root._answered(mine, "");
                }
            }
            onError: root._answered(mine ?? root._asked, "")
            parser: SplitParser {
                onRead: line => root._answered(connection.mine, line)
            }
        }
    }

    // ── Events ───────────────────────────────────────────────────────────────
    Socket {
        id: events
        path: root.socketPath
        connected: true
        onConnectionStateChanged: {
            if (connected) {
                write(JSON.stringify({ cmd: "subscribe", events: ["workspaces", "windows", "overview", "keyboard_layout"] }) + "\n");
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
                    // A new connection brings all of it again.
                    console.warn("umbriel: couldn't read an event:", line.slice(0, 200));
                    Qt.callLater(() => events.connected = false);
                    return;
                }
                root._onEvent(e.event, e.data);
            }
        }
    }

    Timer {
        id: retry
        interval: 2000
        onTriggered: events.connected = true
    }

    // As Umbriel gives them.
    property var _windows: []
    property var _workspaces: []

    // Each brings all there is, not what changed.
    function _onEvent(name, data) {
        switch (name) {
        case "workspaces":
            root._workspaces = data;
            break;
        case "windows":
            root._windows = data;
            break;
        case "keyboard_layout":
            root.layoutNames = data.names;
            root.layoutIndex = data.current_index;
            return;
        case "overview":
            root.overviewOpen = data.open;
            return;
        default:
            return;
        }
        // Several come at once (a window opening on a new workspace).
        Qt.callLater(root._publish);
    }

    property string _wsWas: ""
    property string _winWas: ""
    // The screens tiled windows cover, by name, a line each.
    property string _covered: ""

    function _publish() {
        const ws = root._workspaces.map(w => ({
            id: w.id, idx: w.index, name: w.named ? w.name : "", output: w.output,
            active: w.active, focused: w.focused
        })).sort((a, b) => a.output === b.output ? a.idx - b.idx : a.output < b.output ? -1 : 1);
        const wsNow = JSON.stringify(ws);
        if (wsNow !== root._wsWas) {
            root._wsWas = wsNow;
            root.workspaces = ws;
        }

        const on = {};
        for (const w of root._windows)
            (on[w.workspace] = on[w.workspace] ?? []).push(w);

        // Only the scrolling layout has columns: elsewhere they're told by
        // where they stand.
        const place = {};
        for (const id in on) {
            const tiled = on[id].filter(w => !w.floating && w.column < 0).sort((a, b) => a.x - b.x || a.y - b.y);
            let column = 0, row = 0, x = null;
            for (const w of tiled) {
                row = w.x === x ? row + 1 : 1;
                column += w.x === x ? 0 : 1;
                x = w.x;
                place[w.id] = [column, row];
            }
        }

        // Floating ones after the tiled, which go by column, then row.
        const win = root._windows.map(w => {
            const screen = w.floating ? Quickshell.screens.find(s => s.name === w.output) : null;
            const at = place[w.id] ?? [w.column + 1, w.row + 1];
            return {
                id: w.id, appId: w.app_id ?? "", pid: w.pid ?? 0, workspace: w.workspace,
                floating: w.floating, column: at[0], row: at[1],
                width: w.w, height: w.h,
                x: w.floating ? w.x - (screen?.x ?? 0) : 0, y: w.floating ? w.y - (screen?.y ?? 0) : 0
            };
        }).sort((a, b) => a.floating !== b.floating ? (a.floating ? 1 : -1)
            : a.column - b.column || a.row - b.row || (a.id < b.id ? -1 : 1));
        const winNow = JSON.stringify(win);
        if (winNow !== root._winWas) {
            root._winWas = winNow;
            root.windows = win;
        }

        const here = root._workspaces.find(w => w.focused);
        const front = root._windows.find(w => w.active) ?? root._windows.find(w => w.id === here?.focused_window) ?? null;
        root.focusedWindow = front?.id ?? null;
        root.focusedTitle = front?.title ?? "";
        root.focusedAppId = front?.app_id ?? "";

        root._covered = root._workspaces.filter(w => w.active && root._fills(on[w.id] ?? [], w)).map(w => w.output).join("\n");
    }

    // The windows of a workspace fill its screen. In the scrolling layout
    // it takes columns enough, of those in view; elsewhere one tiled window
    // or more always does.
    function _fills(list, ws) {
        const tiled = list.filter(w => !w.minimized && !w.tab_hidden && (!w.floating || w.maximized || w.fullscreen));
        if (tiled.some(w => w.fullscreen || w.maximized_to_edges))
            return true;
        if (ws.layout !== "scrolling")
            return tiled.length > 0;
        const screen = Quickshell.screens.find(s => s.name === ws.output);
        if (!screen)
            return false;
        const columns = {};
        for (const w of tiled) {
            const seen = Math.min(w.x + w.w, screen.x + screen.width) - Math.max(w.x, screen.x);
            columns[w.column] = Math.max(columns[w.column] ?? 0, seen);
        }
        return Object.values(columns).reduce((a, b) => a + Math.max(0, b), 0) >= screen.width * 0.85;
    }

    // ── Options ──────────────────────────────────────────────────────────────
    // Umbriel takes options while it runs, on top of its config and until it
    // ends. The shell's come in sets, each whole: a desktop theme's, then the
    // customizer's over it. What no set has any more goes back to the config's.
    //
    // A set is { "appearance.corner_radius": 12, … }: numbers, booleans, words
    // and tables (as objects), under the names of `umbriel config schema`.
    readonly property var _order: ["theme", "switches", "look"]
    property var _sets: ({})
    // What Umbriel has been given, as sent, and what it wouldn't take. That's
    // offered again with whatever comes next, and as the config file changes:
    // Umbriel takes nothing while there's an error in it.
    property var _given: ({})
    property var _refused: ({})
    property bool _refusing: false
    property bool _swept: false

    // The options are as the sets have them (after a change).
    signal optionsSet

    function put(set, options) {
        const next = Object.assign({}, root._sets);
        next[set] = options;
        root._sets = next;
        giveTimer.restart();
    }

    // Reads options as they stand: `answer` gets { name: value }, and the
    // names of those that aren't the config's but were set over it.
    function readOptions(names, answer) {
        const values = {}, over = [];
        let left = names.length;
        const done = () => {
            if (--left === 0)
                answer(values, over);
        };
        for (const n of names) {
            root.request({ cmd: "config-get", args: [n] }, r => {
                values[n] = r.value;
                if (r.override)
                    over.push(n);
                done();
            }, done);
        }
    }

    function _toml(v) {
        if (typeof v === "number")
            return Number.isInteger(v) ? String(v) : String(Math.round(v * 10000) / 10000);
        if (typeof v === "boolean")
            return v ? "true" : "false";
        if (typeof v === "string")
            return JSON.stringify(v);
        if (Array.isArray(v))
            return "[" + v.map(root._toml).join(", ") + "]";
        return "{ " + Object.keys(v).map(k => k + " = " + root._toml(v[k])).join(", ") + " }";
    }

    // Umbriel checks each option against the others as it comes, so those
    // that others need go first, and are taken back last: an effect before
    // what names it, a switch's effect before its being a reveal, and its
    // curve before its length (which it won't take with a spring).
    function _rank(name) {
        if (name.startsWith("effects.preset."))
            return 0;
        return name === "animation.workspaces.style" || name === "animation.workspaces.duration_ms" ? 2 : 1;
    }

    // All the shell ever sets. An earlier run of it may have left any of
    // them, for a theme that isn't on any more.
    readonly property var _ours: [
        "appearance.border_width", "appearance.corner_radius", "appearance.blur.enabled", "appearance.blur.radius",
        "appearance.blur.passes", "appearance.blur.saturation", "appearance.shadow.enabled", "appearance.shadow.softness",
        "appearance.shadow.offset_x", "appearance.shadow.offset_y", "colors.shadow", "colors.border.focused",
        "colors.border.unfocused", "layout.gap", "layout.mode", "layout.struts.top", "layout.struts.bottom",
        "layout.struts.left", "layout.struts.right", "animation.enabled", "animation.dim_unfocused.dim",
        "animation.workspaces.enabled", "animation.workspaces.style", "animation.workspaces.effect",
        "animation.workspaces.duration_ms", "animation.workspaces.curve", "effects.border", "effects.border_unfocused",
        "effects.screen", "effects.preset.quickshell-border", "effects.preset.quickshell-screen", "effects.preset.quickshell-panorama"
    ]

    Timer {
        id: giveTimer
        interval: 30
        onTriggered: root._give()
    }

    // Once Umbriel has read it.
    Timer {
        id: offerTimer
        interval: 500
        onTriggered: root._give()
    }

    FileView {
        path: root._refusing ? (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/umbriel/config.toml" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: offerTimer.restart()
    }

    // The sets don't all come at once as the shell starts, so what an
    // earlier run left isn't taken away until they have.
    Timer {
        id: sweepTimer
        interval: 2500
        onTriggered: root._sweep()
    }

    function _wanted() {
        const all = {};
        for (const set of root._order)
            Object.assign(all, root._sets[set] ?? {});
        const out = {};
        for (const n in all)
            out[n] = root._toml(all[n]);
        return out;
    }

    function _give() {
        const want = root._wanted();
        const byRank = (a, b) => root._rank(a) - root._rank(b);
        const gone = Object.keys(Object.assign({}, root._given, root._refused)).filter(n => !(n in want));
        const news = Object.keys(want).filter(n => root._given[n] !== want[n]);
        for (const n of news.sort(byRank)) {
            const text = want[n];
            root._given[n] = text;
            root.request({ cmd: "config-set", args: [n, text] }, () => delete root._refused[n], why => {
                if (root._given[n] === text)
                    delete root._given[n];
                if (root._refused[n] !== text)
                    console.warn("umbriel: wouldn't take", n, "=", text + ":", why);
                root._refused[n] = text;
            });
        }
        root._takeBack(gone);
        if (!root._swept)
            sweepTimer.start();
    }

    function _sweep() {
        root._swept = true;
        const want = root._wanted();
        root._takeBack(root._ours.filter(n => !(n in want)));
    }

    function _takeBack(names) {
        for (const n of names.sort((a, b) => root._rank(b) - root._rank(a))) {
            delete root._given[n];
            delete root._refused[n];
            // It says so when there was nothing to take back.
            root.request({ cmd: "config-unset", args: [n] }, null, () => {});
        }
        // Answered once all of those are.
        root.request({ cmd: "submap" }, () => {
            root._refusing = Object.keys(root._refused).length > 0;
            root.optionsSet();
        });
    }
}
