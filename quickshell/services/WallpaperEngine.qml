pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.settings

// The wallpaper, drawn by Quickshell itself (modules/wallpaper/WallpaperLayer)
// instead of a separate daemon. `set()` starts the transition on every screen
// and runs scripts/wallpaper-apply: ~/.cache/current_wallpaper_source points at
// the file, ~/.cache/current_wallpaper at a still of it (the lock screens and
// the Themes panel read that) and matugen makes the colour scheme from the
// still. A wallpaper can be an image, an animated GIF/WebP or a video; a
// video's still is a frame grabbed from it (scripts/wallpaper-still).
//
// With a wallpaper command set (the picker's settings, e.g. `swww img {}`)
// another program draws the wallpaper instead: WallpaperLayer makes no
// windows, and `set()` runs the command with the file in place of `{}`.
//
// A Wallpaper Engine wallpaper (its folder: the picker's Engine tab,
// services/WorkshopWallpapers) is drawn by linux-wallpaperengine, on the
// Background layer under WallpaperLayer (a Hyprland layer rule orders it
// below, hypr/quickshell.lua; on niri and Umbriel WallpaperLayer is a layer
// up). WallpaperLayer's slot for it shows a still of it, so the theme's
// transition runs into that still; once the transition is over
// linux-wallpaperengine starts (scripts/wallpaper-engine play), and when its
// first frames are up (`engineShowing`) the slot fades out over it. Going to
// another wallpaper, the transition runs over the live wallpaper, and
// linux-wallpaperengine stops after it. It's paused (SIGSTOP) while every
// screen is covered, as videos are. Its first run of a wallpaper leaves a
// full-size screenshot, which becomes the still that matugen and the lock
// screens use.
//
// `qs ipc call wallpaper set <path>` and scripts/setwall end up here too.
Singleton {
    id: root

    // The wallpaper folder (the picker's setting), as an absolute path.
    readonly property string dir: expandHome(SettingsConfig.wallpaperDir).replace(/\/+$/, "") || Quickshell.env("HOME") + "/Pictures/wallpapers"
    readonly property string link: Quickshell.env("HOME") + "/.cache/current_wallpaper"
    readonly property string sourceLink: Quickshell.env("HOME") + "/.cache/current_wallpaper_source"

    // The wallpaper command ("" when Quickshell draws the wallpaper).
    readonly property string command: SettingsConfig.wallpaperCommand.trim()
    readonly property bool external: command !== ""
    // Why the last run of the command failed ("" when it didn't).
    property string commandError: ""

    // Each run of the command: ok, or not with the reason.
    signal commandFinished(bool ok, string message)

    // Absolute path of the wallpaper on screen ("" until the link is read).
    property string current: ""
    // Bumped on every change; layers run their transition on it.
    property int serial: 0
    // Bumped each time the still's link (`link`) has been pointed again:
    // a change, or a Wallpaper Engine wallpaper's first-run screenshot
    // replacing its small workshop preview. Whatever holds the still
    // reloads it on this.
    property int stillSerial: 0
    property bool ready: false
    // The wallpaper drawn on screen, its transition over (WallpaperLayer
    // sets it): a card chosen in the picker grows into the wallpaper, and
    // the picker waits for this before it fades away over it.
    property string drawn: ""
    // The screen (its name) the picker covers while a chosen card grows
    // into the wallpaper: the wallpaper there changes without a transition,
    // which no one would see and which would cost the card its frames.
    property string pickerCovers: ""

    signal changed(string path)

    // What a file is drawn as: "video", "animated" (GIF/WebP, which may
    // still be one frame) or "image".
    function kind(path) {
        const p = String(path ?? "").toLowerCase();
        if (/\/431960\/\d+\/?$/.test(p) || /\/wallpaper_engine\/projects\/[^/]+\/[^/]+\/?$/.test(p))
            return "engine";
        if (/\.(mp4|webm|mkv|mov|m4v)$/.test(p))
            return "video";
        if (/\.(gif|webp)$/.test(p))
            return "animated";
        return "image";
    }

    // "~" and "~/…" to absolute paths.
    function expandHome(path) {
        const p = String(path ?? "").trim();
        if (p === "~" || p.startsWith("~/"))
            return Quickshell.env("HOME") + p.substring(1);
        return p;
    }

    // A path the other way round, for showing.
    function tildeHome(path) {
        const home = Quickshell.env("HOME");
        return path === home || path.startsWith(home + "/") ? "~" + path.substring(home.length) : path;
    }

    function resolve(path) {
        let p = expandHome(String(path ?? "").trim().replace(/^file:\/\//, ""));
        if (p.length > 0 && !p.startsWith("/"))
            p = dir + "/" + p;
        return p;
    }

    function set(path) {
        const p = resolve(path);
        if (!p)
            return;
        current = p;
        serial++;
        changed(p);
        if (external) {
            if (kind(p) !== "engine")
                runCommand(p);
            syncEngine();
        }
        apply.exec([Quickshell.shellPath("scripts/wallpaper-apply"), p]);
    }

    // ── Wallpaper Engine (linux-wallpaperengine) ─────────────────────────
    // The folder it's asked to draw, and the one it shows (its surface up
    // and its first frames drawn): WallpaperLayer's still makes way then.
    property string engineDir: ""
    property string engineShowing: ""
    property int enginePid: 0
    // A folder linux-wallpaperengine died on, or set up without its
    // picture (a layer's shader it can't compile, say): its still stays up,
    // till another is drawn.
    property string engineFailed: ""
    // Folders it drew without their picture this session: not tried again
    // (a reload forgets them).
    property var _engineBroken: ({})
    // Wallpaper Engine id -> why linux-wallpaperengine didn't draw it, this
    // session (the picker says so when its card is in front).
    property var engineProblems: ({})

    function engineId(dir) {
        return String(dir ?? "").replace(/\/+$/, "").split("/").pop();
    }

    function problemOf(dir) {
        return engineProblems[engineId(dir)] ?? "";
    }

    function _noteProblem(dir, why) {
        const next = Object.assign({}, engineProblems);
        next[engineId(dir)] = why;
        engineProblems = next;
    }
    property bool _restartAdopted: false
    // Whether a linux-wallpaperengine left from before is known about yet.
    property bool engineKnown: false
    // Screen name -> covered (by a fullscreen or tiled window), as
    // WallpaperLayer reports it.
    property var _covered: ({})
    readonly property bool enginePaused: enginePid > 0 && engineShowing !== "" && Quickshell.screens.length > 0
        && Quickshell.screens.every(s => _covered[s.name] === true)

    function setCovered(screen, covered) {
        if (_covered[screen] === covered)
            return;
        const next = Object.assign({}, _covered);
        next[screen] = covered;
        _covered = next;
    }

    // What should be drawn by linux-wallpaperengine: the wallpaper once
    // WallpaperLayer has it on screen (its transition over), or straight
    // away when another program draws the rest.
    function syncEngine() {
        if (!engineKnown)
            return;
        const want = external ? current : drawn;
        // Nothing on screen yet (the shell starting): no change.
        if (!want)
            return;
        if (kind(want) === "engine")
            playEngine(want);
        else if (enginePid > 0 || engineDir)
            stopEngine();
    }

    function playEngine(dir, restart) {
        // (Already drawing it, or about to.)
        if (dir === engineDir && (enginePid > 0 || enginePlay.running) && !restart)
            return;
        if (_engineBroken[dir]) {
            if (enginePid > 0 || engineDir)
                stopEngine();
            engineFailed = dir;
            return;
        }
        engineDir = dir;
        engineShowing = "";
        engineFailed = "";
        // The one before is replaced: its end isn't a failure.
        enginePid = 0;
        engineReady.stop();
        engineFallback.stop();
        enginePlay.dir = dir;
        enginePlay.exec([Quickshell.shellPath("scripts/wallpaper-engine"), "play"].concat(restart ? ["--restart"] : [], [dir], Quickshell.screens.map(s => s.name)));
    }

    function stopEngine() {
        engineDir = "";
        engineShowing = "";
        enginePid = 0;
        engineReady.stop();
        engineFallback.stop();
        engineStop.exec([Quickshell.shellPath("scripts/wallpaper-engine"), "stop"]);
    }

    // Drawn again (its settings changed): the still covers the gap.
    function restartEngine() {
        if (enginePid > 0 && engineDir)
            playEngine(engineDir, true);
    }

    onDrawnChanged: {
        if (!external)
            syncEngine();
    }
    onExternalChanged: syncEngine()
    onEnginePausedChanged: {
        if (enginePid > 0)
            engineSignal.exec(["kill", enginePaused ? "-STOP" : "-CONT", String(enginePid)]);
    }

    Process {
        id: enginePlay
        // The folder this run was for (another may have been asked for
        // since, or this one stopped).
        property string dir: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (enginePlay.dir !== root.engineDir)
                    return;
                let r = {};
                try {
                    r = JSON.parse(text);
                } catch (e) {
                    r = { error: text.trim() || "no answer" };
                }
                if (r.error) {
                    // The still stays: better than nothing.
                    console.warn("wallpaper engine:", r.error);
                    root._noteProblem(root.engineDir, r.error);
                    root.engineFailed = root.engineDir;
                    root.engineDir = "";
                    return;
                }
                root.enginePid = r.pid;
                root.watchEngine(r.pid);
                if (r.state === "running") {
                    root.engineShowing = root.engineDir;
                } else {
                    engineFallback.restart();
                    if (r.shot)
                        engineShot.exec([Quickshell.shellPath("scripts/wallpaper-engine"), "shot", r.shot]);
                }
            }
        }
    }

    Process {
        id: engineStop
    }

    function watchEngine(pid) {
        engineWatch.exec(["sh", "-c", 'while kill -0 "$1" 2>/dev/null; do sleep 1; done; echo "$1"', "sh", String(pid)]);
    }

    // Says which linux-wallpaperengine ended (a watch that's replaced says
    // nothing). If it's the one drawing and that wasn't asked for (it
    // crashed, or can't draw this wallpaper), the still stays.
    Process {
        id: engineWatch
        stdout: StdioCollector {
            onStreamFinished: root._engineEnded(parseInt(text))
        }
    }

    function _engineEnded(pid) {
        if (!(pid > 0) || pid !== enginePid)
            return;
        console.warn("wallpaper engine: linux-wallpaperengine stopped drawing", engineDir, "(see ~/.cache/quickshell/wallpaper-engine.log)");
        _noteProblem(engineDir, "linux-wallpaperengine stopped while drawing this one (see ~/.cache/quickshell/wallpaper-engine.log)");
        engineFailed = engineDir;
        engineShowing = "";
        enginePid = 0;
        engineDir = "";
        engineReady.stop();
        engineFallback.stop();
    }

    Process {
        id: engineSignal
    }

    // Its first run of a wallpaper took a screenshot: the still (and the
    // colours) from that, rather than the small workshop preview (a blank
    // one is dropped: the script exits 1).
    Process {
        id: engineShot
        onExited: code => {
            if (code !== 0)
                return;
            WorkshopWallpapers.refresh();
            if (root.kind(root.current) === "engine" && root.current === root.engineDir)
                apply.exec([Quickshell.shellPath("scripts/wallpaper-apply"), root.current]);
        }
    }

    // Its surface is mapped: a moment for the first frames, then it shows.
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.data !== "linux-wallpaperengine" || !root.engineDir)
                return;
            if (event.name === "openlayer" && root.engineShowing === "" && root.enginePid > 0) {
                engineFallback.stop();
                engineReady.restart();
            }
        }
    }

    // The others aren't told: asked, until it's there.
    Timer {
        running: Compositor.backend !== null && root.engineDir !== "" && root.enginePid > 0 && root.engineShowing === "" && engineFallback.running
        interval: 300
        repeat: true
        onTriggered: Compositor.backend.layerNames(names => {
            if (engineFallback.running && names.includes("linux-wallpaperengine")) {
                engineFallback.stop();
                engineReady.restart();
            }
        })
    }

    Timer {
        id: engineReady
        interval: 900
        onTriggered: root._checkEngine()
    }

    // No word from the compositor: shown anyway after a while.
    Timer {
        id: engineFallback
        interval: 12000
        onTriggered: root._checkEngine()
    }

    // Before the still makes way: did it set up the wallpaper's picture?
    // (Its log says which layers it couldn't; without the main one it's
    // its clear colour and some particles.) If not, it's stopped and the
    // still stays.
    function _checkEngine() {
        if (!engineDir || enginePid <= 0)
            return;
        engineHealth.dir = engineDir;
        engineHealth.exec([Quickshell.shellPath("scripts/wallpaper-engine"), "health", engineDir]);
    }

    Process {
        id: engineHealth
        property string dir: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r = { ok: true };
                try {
                    r = JSON.parse(text);
                } catch (e) {}
                if (engineHealth.dir !== root.engineDir || root.enginePid <= 0)
                    return;
                if (r.ok !== false) {
                    root.engineShowing = root.engineDir;
                    return;
                }
                console.warn("wallpaper engine: linux-wallpaperengine couldn't set up", (r.layers || []).join(", "), "in", engineHealth.dir, "(its still is shown)");
                const broken = Object.assign({}, root._engineBroken);
                broken[engineHealth.dir] = true;
                root._engineBroken = broken;
                root._noteProblem(engineHealth.dir, "linux-wallpaperengine couldn't set up this one's picture (a shader it can't compile)");
                root.stopEngine();
                root.engineFailed = engineHealth.dir;
            }
        }
    }

    // A linux-wallpaperengine from before (the shell reloaded): taken over
    // if it draws the wallpaper still wanted, stopped otherwise.
    Process {
        running: true
        command: [Quickshell.shellPath("scripts/wallpaper-engine"), "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.pid > 0) {
                        root.enginePid = r.pid;
                        root.engineDir = r.dir;
                        root.watchEngine(r.pid);
                        // It may have been left paused.
                        engineSignal.exec(["kill", "-CONT", String(r.pid)]);
                        // Drawn another way than it's set to now: again.
                        if (r.scaling && r.scaling !== WorkshopWallpapers.scaling)
                            root._restartAdopted = true;
                        root._checkEngine();
                    }
                } catch (e) {}
                root.engineKnown = true;
                root.syncEngine();
                if (root._restartAdopted) {
                    root._restartAdopted = false;
                    root.restartEngine();
                }
            }
        }
    }

    // The command as a script taking the file as $1: each `{}` becomes it,
    // quoted for wherever the `{}` stands (bare, in "…" or in '…'), and with
    // no `{}` the file goes last.
    function fileInCommand(cmd) {
        let out = "";
        let quote = "";
        let found = false;
        for (let i = 0; i < cmd.length; i++) {
            const c = cmd[i];
            if (c === "{" && cmd[i + 1] === "}") {
                found = true;
                i++;
                out += quote === "'" ? "'\"$1\"'" : quote === "\"" ? "$1" : "\"$1\"";
                continue;
            }
            if (c === "\\" && quote !== "'") {
                out += c + (cmd[i + 1] ?? "");
                i++;
                continue;
            }
            if (quote === "" && (c === "'" || c === "\""))
                quote = c;
            else if (c === quote)
                quote = "";
            out += c;
        }
        return found ? out : out + ' "$1"';
    }

    // Runs the wallpaper command on a file (see fileInCommand). A command still
    // running after two seconds is taken for a daemon (swaybg, mpvpaper) and
    // left running on its own; one that ends sooner reports how it went.
    function runCommand(path) {
        if (!external || !path)
            return;
        const cmd = fileInCommand(command);
        // Prints "<exit code>\t<last line of its errors>" when it's done.
        const script = 'err=$(mktemp)\n'
            + '{ ' + cmd + '\n} </dev/null >/dev/null 2>"$err" &\n'
            + 'pid=$!\n'
            + 'for i in $(seq 20); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done\n'
            + 'if kill -0 $pid 2>/dev/null; then code=0; else wait $pid; code=$?; fi\n'
            + 'printf "%s\\t%s" "$code" "$(grep . "$err" | tail -n 1)"; rm -f "$err"\n';
        commandRun.exec(["sh", "-c", script, "sh", path]);
    }

    Process {
        id: commandRun
        stdout: StdioCollector {
            onStreamFinished: {
                const tab = text.indexOf("\t");
                const code = parseInt(text.substring(0, tab));
                const ok = code === 0;
                root.commandError = ok ? "" : text.substring(tab + 1).trim() || "exit code " + code;
                if (!ok)
                    console.warn("wallpaper command:", root.commandError);
                root.commandFinished(ok, root.commandError);
            }
        }
    }

    Process {
        id: apply
        onExited: root.stillSerial++
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim())
                    console.warn("wallpaper:", text.trim());
            }
        }
    }

    // What was on screen last session (the still's link, from before
    // videos had their own).
    Process {
        running: true
        command: ["sh", "-c", "for l in \"$1\" \"$2\"; do [ -e \"$l\" ] && exec readlink -f \"$l\"; done", "sh", root.sourceLink, root.link]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.current) {
                    root.current = text.trim();
                    // Tools that don't remember (swaybg, hyprpaper) get
                    // last session's wallpaper back.
                    if (root.kind(root.current) !== "engine")
                        root.runCommand(root.current);
                }
                root.ready = true;
                if (root.external)
                    root.syncEngine();
            }
        }
    }
}
