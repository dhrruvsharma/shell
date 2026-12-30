pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The windows' look, set in the customizer's book: gaps,
// borders, corners, opacity, blur, shadows, dimming, animations and the
// layout. Each is either left to the desktop theme or the compositor's
// config, or set here; what's set here goes on top of them.
//
// On Hyprland it's applied with `hyprctl eval`, like the desktop theme's own
// overrides: DesktopTheme puts these after its own whenever it applies
// (switching themes, after a reload), and without a theme they're put back
// here after a reload. Letting one go back to the theme's or the config's
// takes a reload (which DesktopTheme answers by applying itself again).
//
// The settings go by Hyprland's names. Umbriel has most of them under its
// own (_umbriel, _fromUmbriel), and services/Umbriel lays them over the
// theme's; the ones it hasn't (`takes`) are left out of the book there. niri
// takes its options from its config alone (Compositor.canSetOptions), so
// there nothing is applied and the book has no chapter on windows.
//
// Settings: ~/.config/quickshell/windowlook.json ({ "decoration.rounding":
// 12, … }).
Singleton {
    id: root

    // What can be set: its Hyprland option, kind, and range.
    readonly property var options: ({
        "general.gaps_in": { kind: "int", min: 0, max: 40 },
        "general.gaps_out": { kind: "int", min: 0, max: 80 },
        "general.border_size": { kind: "int", min: 0, max: 12 },
        "general.layout": { kind: "str", values: ["dwindle", "master", "scrolling"] },
        "decoration.rounding": { kind: "int", min: 0, max: 40 },
        "decoration.rounding_power": { kind: "float", min: 1, max: 10 },
        "decoration.active_opacity": { kind: "float", min: 0.2, max: 1 },
        "decoration.inactive_opacity": { kind: "float", min: 0.2, max: 1 },
        "decoration.dim_inactive": { kind: "bool" },
        "decoration.dim_strength": { kind: "float", min: 0, max: 0.8 },
        "decoration.blur.enabled": { kind: "bool" },
        "decoration.blur.size": { kind: "int", min: 1, max: 24 },
        "decoration.blur.passes": { kind: "int", min: 1, max: 6 },
        "decoration.blur.vibrancy": { kind: "float", min: 0, max: 1 },
        "decoration.shadow.enabled": { kind: "bool" },
        "decoration.shadow.range": { kind: "int", min: 0, max: 80 },
        "decoration.shadow.render_power": { kind: "int", min: 1, max: 4 },
        "animations.enabled": { kind: "bool" }
    })

    // Umbriel sets how solid windows are by rule, in its config, and has its
    // own fall-off for corners and shadows.
    readonly property var _hyprOnly: ["decoration.rounding_power", "decoration.active_opacity",
        "decoration.inactive_opacity", "decoration.shadow.render_power"]

    // Whether the compositor has the option.
    function takes(key) {
        return Compositor.canSetOptions && !(Compositor.isUmbriel && root._hyprOnly.includes(key));
    }

    // Only the main shell applies them.
    property bool manage: false

    readonly property var overrides: adapter.overrides
    readonly property int count: Object.keys(adapter.overrides).length

    // What the compositor had for each while it wasn't set here (the
    // theme's or the config's), as last read; and what it has now.
    property var base: ({})
    property var live: ({})

    function has(key) {
        return key in adapter.overrides;
    }

    // The value in force: set here, or as the compositor has it.
    function value(key) {
        if (key in adapter.overrides)
            return adapter.overrides[key];
        return root.live[key] ?? root.base[key];
    }

    function set(key, v) {
        const o = root.options[key];
        if (!o)
            return;
        let val = v;
        if (o.kind === "int")
            val = Math.round(Math.max(o.min, Math.min(o.max, Number(v))));
        else if (o.kind === "float")
            val = Math.round(Math.max(o.min, Math.min(o.max, Number(v))) * 100) / 100;
        else if (o.kind === "bool")
            val = !!v;
        else if (!o.values.includes(v))
            return;
        if (adapter.overrides[key] === val)
            return;
        if (!(key in adapter.overrides) && root.live[key] !== undefined) {
            const b = Object.assign({}, root.base);
            b[key] = root.live[key];
            root.base = b;
        }
        const next = Object.assign({}, adapter.overrides);
        next[key] = val;
        adapter.overrides = next;
        applyTimer.restart();
    }

    // Back to the theme's or the config's.
    function clear(keys) {
        const list = Array.isArray(keys) ? keys : [keys];
        const next = Object.assign({}, adapter.overrides);
        let changed = false;
        for (const k of list) {
            if (k in next) {
                delete next[k];
                changed = true;
            }
        }
        if (!changed)
            return;
        adapter.overrides = next;
        root._reload();
    }

    function clearAll() {
        root.clear(Object.keys(adapter.overrides));
    }

    // The overrides as Lua: one hl.config({...}) call, or "".
    function lua() {
        const keys = Object.keys(adapter.overrides).filter(k => k in root.options
            && (root.options[k].kind !== "str" || root.options[k].values.includes(adapter.overrides[k])));
        if (keys.length === 0)
            return "";
        const tree = {};
        for (const k of keys) {
            const parts = k.split(".");
            let node = tree;
            for (let i = 0; i < parts.length - 1; i++)
                node = node[parts[i]] = node[parts[i]] ?? {};
            node[parts[parts.length - 1]] = adapter.overrides[k];
        }
        const emit = node => "{ " + Object.keys(node).map(k => {
            const v = node[k];
            if (typeof v === "object")
                return k + " = " + emit(v);
            if (typeof v === "string")
                return k + " = \"" + v.replace(/[^a-z_]/g, "") + "\"";
            if (typeof v === "boolean")
                return k + " = " + (v ? "true" : "false");
            return k + " = " + Number(v);
        }).join(", ") + " }";
        return "hl.config(" + emit(tree) + ")";
    }

    // ── Umbriel ──────────────────────────────────────────────────────────────
    readonly property var _umbrielNames: ["layout.gap", "layout.struts.left", "layout.mode", "appearance.border_width",
        "appearance.corner_radius", "animation.dim_unfocused.dim", "appearance.blur.enabled", "appearance.blur.radius",
        "appearance.blur.passes", "appearance.blur.saturation", "appearance.shadow.enabled", "appearance.shadow.softness",
        "animation.enabled"]

    // Hyprland's gaps_in is each window's own, so two of them make a gap;
    // the screen's edges have Umbriel's gap and its struts.
    function _fromUmbriel(o) {
        const dim = o["animation.dim_unfocused.dim"];
        return {
            "general.gaps_in": o["layout.gap"] / 2,
            "general.gaps_out": o["layout.gap"] + o["layout.struts.left"],
            "general.border_size": o["appearance.border_width"],
            "general.layout": o["layout.mode"],
            "decoration.rounding": o["appearance.corner_radius"],
            "decoration.dim_inactive": dim > 0,
            "decoration.dim_strength": dim > 0 ? dim : root.live["decoration.dim_strength"] ?? 0.3,
            "decoration.blur.enabled": o["appearance.blur.enabled"],
            "decoration.blur.size": o["appearance.blur.radius"],
            "decoration.blur.passes": o["appearance.blur.passes"],
            "decoration.blur.vibrancy": Math.max(0, o["appearance.blur.saturation"] - 1),
            "decoration.shadow.enabled": o["appearance.shadow.enabled"],
            "decoration.shadow.range": o["appearance.shadow.softness"],
            "animations.enabled": o["animation.enabled"]
        };
    }

    function _umbriel() {
        const has = root.has, v = root.value, out = {};
        const plain = {
            "general.border_size": "appearance.border_width", "general.layout": "layout.mode",
            "decoration.rounding": "appearance.corner_radius", "decoration.blur.enabled": "appearance.blur.enabled",
            "decoration.blur.size": "appearance.blur.radius", "decoration.blur.passes": "appearance.blur.passes",
            "decoration.shadow.enabled": "appearance.shadow.enabled", "decoration.shadow.range": "appearance.shadow.softness",
            "animations.enabled": "animation.enabled"
        };
        for (const k in plain) {
            if (has(k))
                out[plain[k]] = v(k);
        }
        if (has("decoration.blur.vibrancy"))
            out["appearance.blur.saturation"] = 1 + v("decoration.blur.vibrancy");
        if (has("decoration.dim_inactive") || has("decoration.dim_strength"))
            out["animation.dim_unfocused.dim"] = v("decoration.dim_inactive") ? v("decoration.dim_strength") : 0;
        const gap = 2 * v("general.gaps_in");
        if (has("general.gaps_in"))
            out["layout.gap"] = gap;
        if (has("general.gaps_out") || has("general.gaps_in") && gap !== 2 * (root.base["general.gaps_in"] ?? NaN)) {
            for (const side of ["left", "right", "top", "bottom"])
                out["layout.struts." + side] = v("general.gaps_out") - gap;
        }
        return out;
    }

    function apply() {
        if (!root.manage || !Compositor.canSetOptions)
            return;
        if (Compositor.isUmbriel) {
            // Some depend on what Umbriel has for others.
            if (Object.keys(root.live).length === 0)
                Umbriel.readOptions(root._umbrielNames, (o, over) => {
                    root._took(root._fromUmbriel(o), over.length === 0);
                    Umbriel.put("look", root._umbriel());
                });
            else
                Umbriel.put("look", root._umbriel());
            root._applied = Object.keys(adapter.overrides);
            return;
        }
        const lua = root.lua();
        if (lua)
            hyprctl.exec(["hyprctl", "eval", lua]);
        root._applied = Object.keys(adapter.overrides);
        refreshTimer.restart();
    }

    // What was last put in force here: a key gone from the file since (an
    // edit by hand) needs the reload that lets the theme's or config's back.
    property var _applied: []

    // One by its option, from text (IPC): "true"/"false", a number, a word.
    function setText(key, text) {
        const t = String(text).trim();
        root.set(key, t === "true" ? true : t === "false" ? false : isNaN(Number(t)) ? t : Number(t));
    }

    // A reload drops every runtime override; the theme (or we, without one)
    // put theirs back once it's done.
    property bool _reloading: false

    function _reload() {
        if (!root.manage || !Compositor.canSetOptions)
            return;
        if (Compositor.isUmbriel) {
            root.apply();
            return;
        }
        root._reloading = true;
        reloadGuard.restart();
        hyprctl.exec(["hyprctl", "reload"]);
    }

    // Reads what the compositor has for each option now.
    function refresh() {
        if (!Compositor.canSetOptions)
            return;
        if (Compositor.isUmbriel) {
            Umbriel.readOptions(root._umbrielNames, o => root._took(root._fromUmbriel(o)));
            return;
        }
        const names = Object.keys(root.options).map(k => k.split(".").join(":"));
        reader.exec(["sh", "-c", "printf '['; s=; for o in \"$@\"; do printf '%s' \"$s\"; s=,; hyprctl -j getoption \"$o\"; done; printf ']'", "sh"].concat(names));
    }

    Timer {
        id: applyTimer
        interval: 70
        onTriggered: root.apply()
    }

    Timer {
        id: refreshTimer
        interval: 400
        onTriggered: root.refresh()
    }

    Timer {
        id: reloadGuard
        interval: 3000
        onTriggered: root._reloading = false
    }

    // After a reload (ours, the theme's, a new wallpaper's colours): put
    // ours back if no theme is going to.
    Timer {
        id: reapply
        interval: 350
        onTriggered: {
            if (!(DesktopTheme.manage && DesktopTheme.enabled))
                root.apply();
            else
                refreshTimer.restart();
        }
    }

    onManageChanged: if (root.manage) reapply.restart()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "configreloaded")
                return;
            root._reloading = false;
            if (root.manage)
                reapply.restart();
        }
    }

    Connections {
        target: Compositor.isUmbriel ? Umbriel : null

        function onOptionsSet() {
            refreshTimer.restart();
        }
    }

    Process {
        id: hyprctl
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                if (out.startsWith("error"))
                    console.warn("window look:", out);
            }
        }
    }

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try {
                    list = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const now = {};
                for (const o of list) {
                    const key = String(o.option ?? "").split(":").join(".");
                    if (!(key in root.options))
                        continue;
                    let v = o.int ?? o.float ?? o.bool ?? o.str;
                    if (v === undefined && typeof o.css === "string")
                        v = Number(o.css.trim().split(/\s+/)[0]);
                    if (v !== undefined)
                        now[key] = v;
                }
                root._took(now);
            }
        }
    }

    // `before`: none of ours were on yet.
    function _took(now, before) {
        root.live = now;
        const b = Object.assign({}, root.base);
        for (const k of Object.keys(now))
            if (before || !(k in adapter.overrides))
                b[k] = now[k];
        root.base = b;
    }

    // ── Settings file ────────────────────────────────────────────────────────
    property double _quietUntil: 0

    Timer {
        id: writeTimer
        interval: 200
        onTriggered: {
            root._quietUntil = Date.now() + 600;
            settingsFile.writeAdapter();
        }
    }

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/windowlook.json"
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root._quietUntil)
                reload();
        }
        onLoaded: {
            if (root._applied.some(k => !(k in adapter.overrides)))
                root._reload();
            else
                applyTimer.restart();
        }
        onAdapterUpdated: writeTimer.restart()

        adapter: JsonAdapter {
            id: adapter
            property var overrides: ({})
        }
    }
}
