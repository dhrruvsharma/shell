pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// Wallpaper Engine (Steam) wallpapers, for the picker's Engine tab: the ones
// installed (every Steam library's workshop folder for app 431960, and
// Wallpaper Engine's own projects), and the Steam Workshop to browse,
// subscribe and download from. linux-wallpaperengine draws them; see
// WallpaperEngine (the shell's wallpaper, which hands an installed one's
// folder to it) and scripts/wallpaper-engine (everything Steam).
//
// Its settings and the Steam Web API key are kept out of the dotfiles, in
// ~/.local/share/wallpaper-engine/config.json (mode 600): the key is a
// secret, and settings.json is tracked.
//
// Subscribing needs the Steam client running and logged in; the script
// talks to it through the Steamworks API as Wallpaper Engine, and Steam
// downloads the item as it would for the Windows app.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/wallpaper-engine")
    readonly property string dataDir: Quickshell.env("HOME") + "/.local/share/wallpaper-engine"
    readonly property string configPath: dataDir + "/config.json"

    // ── Settings (config.json) ───────────────────────────────────────────
    property var config: ({})
    readonly property string apiKey: String(config.steamApiKey ?? "").trim()
    readonly property int fps: Number(config.fps) > 0 ? Number(config.fps) : 30
    // 0: silent.
    readonly property int volume: Math.max(0, Math.min(100, Number(config.volume) || 0))
    // How a wallpaper meets a screen of another shape: "stretch", all of it
    // (as Wallpaper Engine draws scenes on Windows), or "fill", cut to
    // cover the screen.
    readonly property string scaling: config.scaling === "fill" ? "fill" : "stretch"
    // The Workshop's filters, kept with the rest.
    readonly property string sort: config.workshopSort ?? "trend"
    readonly property int days: Number(config.workshopDays) > 0 ? Number(config.workshopDays) : 7
    // (Web wallpapers crash the linux-wallpaperengine of 2026-12: not by
    // default.)
    readonly property var types: config.workshopTypes ?? ["Scene", "Video"]
    readonly property var ratings: config.workshopRatings ?? ["Everyone"]

    // linux-wallpaperengine on PATH (null until checked).
    property var playerInstalled: null
    // Valve's libsteam_api.so, which subscribing needs (null until checked).
    property var sdkInstalled: null
    property string sdkError: ""
    property var _sdkDone: null

    function checkSdk() {
        sdkCheck.running = true;
    }

    // Fetches the Steamworks library (scripts/wallpaper-engine fetch-sdk);
    // `done(ok)` after.
    function fetchSdk(done) {
        _sdkDone = done ?? null;
        sdkError = "";
        sdkFetch.exec([script, "fetch-sdk"]);
    }

    // Changes some settings (merged into the file; null removes one).
    function configure(changes) {
        const next = Object.assign({}, config);
        for (const k in changes) {
            if (changes[k] === null || changes[k] === undefined)
                delete next[k];
            else
                next[k] = changes[k];
        }
        config = next;
        writer.exec(["sh", "-c", 'umask 077; mkdir -p "$1" && printf "%s\\n" "$3" > "$2.tmp" && mv -f "$2.tmp" "$2"',
            "sh", dataDir, configPath, JSON.stringify(next, null, 2)]);
    }

    // Screenshots (stills) are of a wallpaper as it was drawn: another
    // scaling, and they're taken again.
    function setScaling(mode) {
        if (mode === scaling)
            return;
        configure({ scaling: mode });
        shotsForgetter.exec(["sh", "-c", 'rm -f "$1"/we-[0-9]*.png "$1"/we-[0-9]*.png.blank', "sh",
            Quickshell.env("HOME") + "/.cache/quickshell/wallpaper-frames"]);
    }

    Process {
        id: shotsForgetter
        onExited: {
            root._stillsTried = ({});
            root.refresh();
            WallpaperEngine.restartEngine();
        }
    }

    // ── Installed ────────────────────────────────────────────────────────
    // [{ id, dir, title, type, file, preview, still, rating, tags,
    //    drawable, modified }], by title.
    property var installed: []
    property bool scanned: false
    readonly property bool scanning: lister.running
    // id -> entry, dir -> entry.
    readonly property var byId: {
        const m = {};
        for (const w of installed)
            m[w.id] = w;
        return m;
    }
    readonly property var byDir: {
        const m = {};
        for (const w of installed)
            m[w.dir] = w;
        return m;
    }

    function refresh() {
        if (lister.running)
            _rescan = true;
        else
            lister.running = true;
    }
    property bool _rescan: false

    function isInstalled(id) {
        return !!byId[id];
    }

    // The best still of an installed wallpaper's folder ("" until listed).
    function stillOf(dir) {
        const w = entryOf(dir);
        return w ? w.still : "";
    }

    // An installed wallpaper's title, from its folder.
    function titleOf(dir) {
        const w = entryOf(dir);
        return w ? w.title : "";
    }

    // The entry for a folder (by its id when the path is another way
    // there, through a link).
    function entryOf(dir) {
        return byDir[dir] ?? byId[String(dir).replace(/\/+$/, "").split("/").pop()] ?? null;
    }

    // ── The Workshop ─────────────────────────────────────────────────────
    property var results: []
    property string search: ""
    property string cursor: "*"
    property bool hasMore: false
    property int total: 0
    readonly property bool fetching: browser.running
    property string error: ""
    property bool _refetch: false

    function setFilters(changes) {
        configure(changes);
        fetch(true);
    }

    function updateSearch(text) {
        search = String(text ?? "").trim();
        fetch(true);
    }

    function fetch(reset) {
        if (reset) {
            results = [];
            cursor = "*";
            hasMore = false;
            total = 0;
        }
        error = "";
        if (!apiKey) {
            error = "nokey";
            return;
        }
        if (browser.running) {
            if (reset)
                _refetch = true;
            return;
        }
        browser.exec([script, "browse", JSON.stringify({ sort, days, search, types, ratings, cursor, per: 40 })]);
    }

    function fetchNext() {
        if (hasMore && !browser.running && !error)
            fetch(false);
    }

    function resetSearch() {
        search = "";
        results = [];
        cursor = "*";
        hasMore = false;
        error = "";
    }

    // ── Subscribing (the Wallhaven service's names, so the picker treats
    // both the same) ──────────────────────────────────────────────────────
    property string downloadingWallpaperId: ""
    property real downloadProgress: 0
    property string downloadError: ""
    // Subscribed, waiting for Steam to start the download.
    property bool subscribing: false
    property bool _setWhenDone: false

    // Subscribes to a Workshop result, and once Steam has downloaded it,
    // sets it as the wallpaper (unless `setIt` is false).
    function subscribeAndSet(item, setIt) {
        if (downloadingWallpaperId !== "" || !item)
            return;
        if (_gone[item.id]) {
            const gone = Object.assign({}, _gone);
            delete gone[item.id];
            _gone = gone;
        }
        downloadingWallpaperId = item.id;
        downloadProgress = 0;
        downloadError = "";
        subscribing = true;
        _setWhenDone = setIt !== false;
        subscriber.exec([script, "subscribe", item.id]);
    }

    // ── Unsubscribing ────────────────────────────────────────────────────
    // The item being unsubscribed from, and why the last one failed.
    property string unsubscribingId: ""
    property string unsubscribeError: ""
    // Unsubscribed this session: left out of the list (Steam can take a
    // while to delete the folder) unless subscribed again.
    property var _gone: ({})

    // A wallpaper subscribed to on Steam (not one of Wallpaper Engine's
    // own projects): its id, or "".
    function subscribedId(dir) {
        const m = String(dir ?? "").match(/\/workshop\/content\/431960\/(\d+)\/?$/);
        return m ? m[1] : "";
    }

    function unsubscribe(id) {
        if (!id || unsubscriber.running)
            return;
        unsubscribingId = id;
        unsubscribeError = "";
        unsubscriber.exec([script, "unsubscribe", id]);
    }

    Process {
        id: unsubscriber
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.error) {
                        root.unsubscribeError = r.error;
                    } else {
                        const gone = Object.assign({}, root._gone);
                        gone[root.unsubscribingId] = true;
                        root._gone = gone;
                        root.installed = root.installed.filter(w => !gone[w.id]);
                    }
                } catch (e) {
                    root.unsubscribeError = "unsubscribing failed: " + (text.trim() || "no answer");
                }
            }
        }
        onExited: {
            root.unsubscribingId = "";
            root.refresh();
        }
    }

    // ── Optimizing a video wallpaper for the screen ──────────────────────
    // A video re-encoded to a little more than the largest screen needs, at
    // the engine's frame rate (scripts/wallpaper-engine optimize): drawn in
    // place of the original, which stays as Steam put it.
    readonly property int screenWidth: Math.max(1, ...Quickshell.screens.map(s => Math.round(s.width * (s.devicePixelRatio || 1))))
    readonly property int screenHeight: Math.max(1, ...Quickshell.screens.map(s => Math.round(s.height * (s.devicePixelRatio || 1))))
    // Folder -> what `probe` said of it ({video, source, target, optimized}).
    property var probes: ({})
    property string _probing: ""
    property var _probeQueue: []
    // The folder being optimized, how far along, and why the last one failed.
    property string optimizingDir: ""
    property real optimizeProgress: 0
    property string optimizeError: ""

    // Finds out (once a session, or after a change) whether a video
    // wallpaper is worth optimizing.
    function probe(dir) {
        if (!dir || probes[dir] !== undefined || _probing === dir || _probeQueue.indexOf(dir) >= 0)
            return;
        _probeQueue = _probeQueue.concat([dir]);
        _nextProbe();
    }

    function _nextProbe() {
        if (prober.running || _probeQueue.length === 0)
            return;
        _probing = _probeQueue[0];
        _probeQueue = _probeQueue.slice(1);
        prober.exec([script, "probe", _probing, String(screenWidth), String(screenHeight)]);
    }

    function _setProbe(dir, r) {
        const next = Object.assign({}, probes);
        if (r === undefined)
            delete next[dir];
        else
            next[dir] = r;
        probes = next;
    }

    Process {
        id: prober
        stdout: StdioCollector {
            onStreamFinished: {
                let r = null;
                try {
                    r = JSON.parse(text);
                } catch (e) {}
                root._setProbe(root._probing, r && !r.error ? r : null);
            }
        }
        onExited: {
            root._probing = "";
            root._nextProbe();
        }
    }

    function optimize(dir) {
        if (!dir || optimizer.running)
            return;
        optimizingDir = dir;
        optimizeProgress = 0;
        optimizeError = "";
        optimizer.exec([script, "optimize", dir, String(screenWidth), String(screenHeight)]);
    }

    // Back to the original video.
    function unoptimize(dir) {
        if (!dir || optimizer.running || unoptimizer.running)
            return;
        unoptimizer.dir = dir;
        unoptimizer.exec([script, "unoptimize", dir]);
    }

    // The engine drawing DIR starts again on the video now there.
    function _changed(dir) {
        _setProbe(dir, undefined);
        probe(dir);
        if (WallpaperEngine.engineDir === dir)
            WallpaperEngine.restartEngine();
    }

    Process {
        id: optimizer
        stdout: SplitParser {
            onRead: line => {
                let r;
                try {
                    r = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (r.progress !== undefined)
                    root.optimizeProgress = r.progress;
                else if (r.error)
                    root.optimizeError = "Optimizing failed: " + r.error;
                else if (r.done)
                    root.optimizeProgress = 1;
            }
        }
        onExited: code => {
            const dir = root.optimizingDir;
            if (code !== 0 && root.optimizeError === "")
                root.optimizeError = "Optimizing failed (exit code " + code + ")";
            root.optimizingDir = "";
            root._changed(dir);
        }
    }

    Process {
        id: unoptimizer
        property string dir: ""
        onExited: root._changed(dir)
    }

    function cancelDownload() {
        // Steam carries on with it; the picker just stops waiting.
        _setWhenDone = false;
    }

    // Forgets why the last subscription (or unsubscription) failed: it's
    // stale once Steam may have been started since. The picker calls it as
    // it opens and as the card in front changes.
    function clearErrors() {
        if (downloadingWallpaperId === "")
            downloadError = "";
        if (unsubscribingId === "")
            unsubscribeError = "";
        if (optimizingDir === "")
            optimizeError = "";
    }

    Process {
        id: writer
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("wallpaper engine: config:", text.trim());
            }
        }
    }

    FileView {
        id: configFile
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                root.config = c && typeof c === "object" ? c : {};
            } catch (e) {
                console.warn("wallpaper engine: unreadable", root.configPath, e);
            }
        }
    }

    Process {
        id: lister
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text);
                    if (Array.isArray(list))
                        root.installed = list.filter(w => !root._gone[w.id]);
                } catch (e) {
                    console.warn("wallpaper engine: list:", e);
                }
                root.scanned = true;
                root._listed();
                root._makeStills();
            }
        }
        onExited: {
            if (root._rescan) {
                root._rescan = false;
                Qt.callLater(() => lister.running = true);
            }
        }
    }

    Process {
        id: browser
        stdout: StdioCollector {
            onStreamFinished: {
                if (root._refetch)
                    return;
                try {
                    const r = JSON.parse(text);
                    if (r.error) {
                        root.error = r.error;
                        return;
                    }
                    const seen = {};
                    for (const w of root.results)
                        seen[w.id] = true;
                    root.results = root.results.concat(r.items.filter(w => !seen[w.id]));
                    root.total = r.total;
                    root.cursor = r.next || root.cursor;
                    root.hasMore = !!r.next;
                } catch (e) {
                    root.error = "Steam's answer couldn't be read";
                }
            }
        }
        onExited: {
            if (root._refetch) {
                root._refetch = false;
                Qt.callLater(() => root.fetch(true));
            }
        }
    }

    Process {
        id: subscriber
        stdout: SplitParser {
            onRead: line => {
                let r;
                try {
                    r = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (r.error) {
                    root.downloadError = r.error;
                } else if (r.state === "downloading") {
                    root.subscribing = r.total === 0;
                    root.downloadProgress = r.total > 0 ? r.done / r.total : 0;
                } else if (r.state === "installed") {
                    root.subscribing = false;
                    root.downloadProgress = 1;
                    root._installedDir = r.dir;
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.debug("wallpaper engine: subscribe:", text.trim().split("\n").pop());
            }
        }
        onExited: code => {
            root.subscribing = false;
            if (code !== 0 && !root.downloadError)
                root.downloadError = "subscribing failed (" + code + ")";
            if (root._installedDir) {
                root._pendingSet = root._setWhenDone ? root._installedDir : "";
                root._installedDir = "";
                root._awaitList = true;
                root.refresh();
            } else {
                root.downloadingWallpaperId = "";
            }
        }
    }
    property string _installedDir: ""
    property string _pendingSet: ""
    property bool _awaitList: false

    // The list after a download: the download is over, and the wallpaper
    // is set (when it was asked for, and it's listed).
    function _listed() {
        // (A scan from before the download doesn't count.)
        if (!_awaitList || _rescan)
            return;
        _awaitList = false;
        const w = byId[downloadingWallpaperId];
        const wanted = _pendingSet;
        _pendingSet = "";
        if (!w)
            downloadError = "downloaded, but it isn't a wallpaper this can show";
        downloadingWallpaperId = "";
        if (w && wanted)
            WallpaperEngine.set(w.dir);
    }

    // ── Stills ───────────────────────────────────────────────────────────
    // Until linux-wallpaperengine has drawn a wallpaper (and screenshot
    // it), the only picture of it is the workshop preview: 256 px or so,
    // often a GIF, a blur full-screen. A scene's still is put together
    // from its package and a video's frame grabbed instead, in the
    // background (once a session each: one that can't be made isn't
    // tried again), and the list read again after.
    property var _stillsTried: ({})

    function _makeStills() {
        if (stillMaker.running)
            return;
        const ids = installed.filter(w => w.drawable && w.still === w.preview && !_stillsTried[w.id]).map(w => w.id);
        if (ids.length === 0)
            return;
        const tried = Object.assign({}, _stillsTried);
        for (const id of ids)
            tried[id] = true;
        _stillsTried = tried;
        stillMaker.exec(["nice", "-n", "10", script, "stills"].concat(ids));
    }

    Process {
        id: stillMaker
        property bool made: false
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf('"still"') >= 0)
                    stillMaker.made = true;
            }
        }
        onExited: {
            if (made)
                root.refresh();
            made = false;
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v linux-wallpaperengine >/dev/null"]
        onExited: code => root.playerInstalled = code === 0
    }

    Process {
        id: sdkCheck
        running: true
        command: ["test", "-f", root.dataDir + "/libsteam_api.so"]
        onExited: code => root.sdkInstalled = code === 0
    }

    Process {
        id: sdkFetch
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.sdkError = r.error ?? "";
                } catch (e) {
                    root.sdkError = text.trim() || "no answer";
                }
            }
        }
        onExited: code => {
            root.sdkInstalled = code === 0;
            if (root._sdkDone)
                root._sdkDone(code === 0);
            root._sdkDone = null;
        }
    }

    Component.onCompleted: lister.running = true
}
