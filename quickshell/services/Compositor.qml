pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland as Hypr

// The compositor the shell is running on, Hyprland, niri or Umbriel: what
// they all have, given one way (workspaces, windows, the focused screen,
// switching), and what only some of them can do (`can…`), which the rest of
// the shell hides on the others.
//
// niri (services/Niri) has no way to set its options from outside, to change
// its binds while it runs, to picture a single window, or to put a shader
// over the screen. So on niri there are no window settings or keybinds
// manager, desktop themes leave the windows to niri's config, and the
// workspace overview is niri's own.
//
// Umbriel (services/Umbriel) takes options and shaders while it runs. It
// only gives still pictures of single windows, so the overview is its own
// there too.
//
// Anything that isn't niri or Umbriel is taken for Hyprland.
Singleton {
    id: root

    // Each leaves its programs a variable of its own. More than one can be
    // set (one started inside another, or left over from an earlier session):
    // then the desktop's name says which.
    readonly property string id: {
        const set = [["hyprland", "HYPRLAND_INSTANCE_SIGNATURE"], ["niri", "NIRI_SOCKET"], ["umbriel", "UMBRIEL_SOCKET"]]
            .filter(c => Quickshell.env(c[1])).map(c => c[0]);
        const desktop = String(Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").toLowerCase().split(":");
        return set.find(c => desktop.includes(c)) ?? set[0] ?? "hyprland";
    }
    readonly property bool isNiri: root.id === "niri"
    readonly property bool isUmbriel: root.id === "umbriel"
    readonly property bool isHyprland: root.id === "hyprland"
    readonly property string name: root.isNiri ? "niri" : root.isUmbriel ? "Umbriel" : "Hyprland"

    // The service of one that numbers the workspaces of each screen by
    // themselves (both have the same shape), null on Hyprland.
    readonly property var backend: root.isNiri ? Niri : root.isUmbriel ? Umbriel : null

    // ── What it can do ───────────────────────────────────────────────────────
    // Options set while it runs: the customizer's window settings, and a
    // desktop theme's corners, borders and shadows (WindowLook, DesktopTheme).
    readonly property bool canSetOptions: !root.isNiri
    // A shader over the whole screen (a desktop theme's screen effect).
    readonly property bool canShadeScreen: !root.isNiri
    // Live pictures of single windows (the overview, the disc's previews).
    readonly property bool canPictureWindows: root.isHyprland
    // Still ones, by the window's id (components/WindowStill).
    readonly property bool canTakeStills: root.isUmbriel
    // Workspace switches covered by the shell, which then has an overview of
    // the same kind (Panorama)…
    readonly property bool canRouteSwitches: root.isHyprland
    // …or drawn by the compositor itself, with a shader of the shell's.
    readonly property bool canShadeSwitches: root.isUmbriel
    // Its binds read and changed from the keybinds manager (Keybinds).
    readonly property bool canEditBinds: !root.isNiri
    // Its screen-share portal asks the shell what to share (ScreenShare).
    readonly property bool canPickShares: !root.isNiri
    // A workspace exists once you go to it, whatever its number. (The others
    // only have those in use, and an empty one after them.)
    readonly property bool anyWorkspace: root.isHyprland

    // Whether one of the shell's IPC targets does anything here.
    function takesCalls(target) {
        return target === "windowLook" ? root.canSetOptions
            : target === "panorama" ? root.canRouteSwitches || root.canShadeSwitches
            : target === "sharePicker" ? root.canPickShares : true;
    }

    // A layer surface that takes the keyboard "on demand" gets it on Hyprland
    // when the pointer's over it. The others give it when the surface maps or
    // is clicked, so a surface that's always there has to claim it to be
    // typed in as it opens.
    readonly property bool focusNeedsClaim: !root.isHyprland

    // ── Workspaces ───────────────────────────────────────────────────────────
    // The focused workspace's number (below 0 on a special one).
    readonly property int focusedId: root.backend ? root.backend.focusedIdx : Hypr.Hyprland.focusedWorkspace?.id ?? 1
    // The numbers of those there are, in order. (Named in the config of niri
    // or Umbriel, they are there while empty too: those count once they're
    // used, as Hyprland's do. Kept as text between, so that the list only
    // changes when it differs.)
    readonly property string _ids: {
        if (!root.backend)
            return "";
        const spaces = root.backend.spaces;
        const used = spaces.filter(w => w.focused || root.backend.windowsOn(w.idx).length > 0).map(w => w.idx);
        const next = Math.max(0, ...used) + 1;
        return spaces.filter(w => used.includes(w.idx) || !w.name && w.idx <= next).map(w => w.idx).join(" ");
    }
    readonly property var workspaceIds: root.backend ? root._ids.split(" ").filter(s => s !== "").map(Number)
        : Hypr.Hyprland.workspaces.values.map(w => w.id).filter(id => id > 0).sort((a, b) => a - b)
    readonly property int lastId: root.workspaceIds.length > 0 ? root.workspaceIds[root.workspaceIds.length - 1] : 1

    // How many to draw, where a view has room for `least` at least.
    function slots(least) {
        const n = Math.max(least, root.focusedId, root.lastId);
        return root.anyWorkspace ? n : Math.max(1, Math.min(n, root.backend.spaces.length));
    }

    // Can be gone to.
    function exists(id) {
        return root.anyWorkspace || root.backend.spaces.some(w => w.idx === id);
    }

    function goTo(id) {
        if (root.backend)
            root.backend.focusWorkspace(id);
        else
            Hyprland.changeWorkspace(id);
    }

    // The windows on a workspace (see appIdOf).
    function windowsOn(id) {
        if (root.backend)
            return root.backend.windowsOn(id);
        return Hypr.Hyprland.workspaces.values.find(w => w.id === id)?.toplevels.values ?? [];
    }

    function occupied(id) {
        return root.windowsOn(id).length > 0;
    }

    // ── Windows ──────────────────────────────────────────────────────────────
    readonly property string activeTitle: root.backend ? root.backend.focusedTitle : Hypr.Hyprland.activeToplevel?.title ?? ""

    // The app of one of windowsOn's.
    function appIdOf(w) {
        return root.backend ? w?.appId ?? "" : w?.wayland?.appId || w?.lastIpcObject?.class || "";
    }

    // ── Screens ──────────────────────────────────────────────────────────────
    readonly property string focusedScreenName: root.backend ? root.backend.focusedOutput : Hypr.Hyprland.focusedMonitor?.name ?? ""
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === root.focusedScreenName) ?? Quickshell.screens[0]

    // Nothing of the desktop shows on a screen but the gaps: a window is
    // tiled or fullscreen there (on niri and Umbriel, columns enough to fill
    // it, and the overview closed). Floating ones don't count.
    function covered(screen) {
        if (root.backend)
            return root.backend.covers(screen);
        const ws = Hypr.Hyprland.monitorFor(screen)?.activeWorkspace ?? null;
        return !!ws && (ws.hasFullscreen || Hyprland.windowList.some(w => w.workspace?.id === ws.id && !w.floating));
    }
}
