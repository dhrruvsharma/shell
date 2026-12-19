pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland as Hypr

// The compositor the shell is running on, Hyprland or niri: what both have,
// given one way (workspaces, windows, the focused screen, switching), and
// what only one of them can do (`can…`), which the rest of the shell hides
// on the other.
//
// niri (services/Niri) has no way to set its options from outside, to change
// its binds while it runs, to picture a single window, or to put a shader
// over the screen. So on niri there are no window settings or keybinds
// manager, desktop themes leave the windows to niri's config, and the
// workspace overview is niri's own.
//
// Anything that isn't niri is taken for Hyprland.
Singleton {
    id: root

    // Both can be set (one started inside the other, or a variable left over
    // from an earlier session): then the desktop's name says which.
    readonly property bool isNiri: {
        if (!Quickshell.env("NIRI_SOCKET"))
            return false;
        return !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
            || String(Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").toLowerCase().split(":").includes("niri");
    }
    readonly property bool isHyprland: !root.isNiri
    readonly property string name: root.isNiri ? "niri" : "Hyprland"

    // ── What it can do ───────────────────────────────────────────────────────
    // Options set while it runs: the customizer's window settings, and a
    // desktop theme's corners, borders and shadows (WindowLook, DesktopTheme).
    readonly property bool canSetOptions: root.isHyprland
    // A shader over the whole screen (a desktop theme's screen effect).
    readonly property bool canShadeScreen: root.isHyprland
    // Live pictures of single windows (the overview, the disc's previews).
    readonly property bool canPictureWindows: root.isHyprland
    // Workspace switches covered by the shell (Panorama).
    readonly property bool canRouteSwitches: root.isHyprland
    // Its binds read and changed from the keybinds manager (Keybinds).
    readonly property bool canEditBinds: root.isHyprland
    // Its screen-share portal asks the shell what to share (ScreenShare).
    readonly property bool canPickShares: root.isHyprland
    // A workspace exists once you go to it, whatever its number. (niri only
    // has those in use, and an empty one after them.)
    readonly property bool anyWorkspace: root.isHyprland

    // Whether one of the shell's IPC targets does anything here.
    function takesCalls(target) {
        return target === "windowLook" ? root.canSetOptions : target === "panorama" ? root.canRouteSwitches
            : target === "sharePicker" ? root.canPickShares : true;
    }

    // A layer surface that takes the keyboard "on demand" gets it on Hyprland
    // when the pointer's over it. niri gives it when the surface maps or is
    // clicked, so a surface that's always there has to claim it to be typed
    // in as it opens.
    readonly property bool focusNeedsClaim: root.isNiri

    // ── Workspaces ───────────────────────────────────────────────────────────
    // The focused workspace's number (below 0 on a special one).
    readonly property int focusedId: root.isNiri ? Niri.focusedIdx : Hypr.Hyprland.focusedWorkspace?.id ?? 1
    // The numbers of those there are, in order. (Named in niri's config, they
    // are there while empty too: those count once they're used, as Hyprland's
    // do. Kept as text between, so that the list only changes when it differs.)
    readonly property string _niriIds: {
        if (!root.isNiri)
            return "";
        const used = Niri.spaces.filter(w => w.focused || Niri.windowsOn(w.idx).length > 0).map(w => w.idx);
        const next = Math.max(0, ...used) + 1;
        return Niri.spaces.filter(w => used.includes(w.idx) || !w.name && w.idx <= next).map(w => w.idx).join(" ");
    }
    readonly property var workspaceIds: root.isNiri ? root._niriIds.split(" ").filter(s => s !== "").map(Number)
        : Hypr.Hyprland.workspaces.values.map(w => w.id).filter(id => id > 0).sort((a, b) => a - b)
    readonly property int lastId: root.workspaceIds.length > 0 ? root.workspaceIds[root.workspaceIds.length - 1] : 1

    // Monitor-local workspace views. Keep the original focused/global
    // API for the disc, overview, customizer, and untested Niri paths.
    function workspaceIdsOnMonitor(monitorName) {
        if (root.isNiri || !monitorName)
            return root.workspaceIds;
        return Hypr.Hyprland.workspaces.values
            .filter(w => w.id > 0 && w.monitor?.name === monitorName)
            .map(w => w.id).sort((a, b) => a - b);
    }

    function activeWorkspaceIdOnMonitor(monitorName) {
        if (root.isNiri || !monitorName)
            return root.focusedId;
        const monitor = Hypr.Hyprland.monitors.values.find(m => m.name === monitorName);
        return monitor?.activeWorkspace?.id ?? 0;
    }

    // How many to draw, where a view has room for `least` at least.
    function slots(least) {
        const n = Math.max(least, root.focusedId, root.lastId);
        return root.anyWorkspace ? n : Math.max(1, Math.min(n, Niri.spaces.length));
    }

    // Can be gone to.
    function exists(id) {
        return root.anyWorkspace || Niri.spaces.some(w => w.idx === id);
    }

    function goTo(id) {
        if (root.isNiri)
            Niri.focusWorkspace(id);
        else
            Hyprland.changeWorkspace(id);
    }

    // The windows on a workspace (see appIdOf).
    function windowsOn(id) {
        if (root.isNiri)
            return Niri.windowsOn(id);
        return Hypr.Hyprland.workspaces.values.find(w => w.id === id)?.toplevels.values ?? [];
    }

    function occupied(id) {
        return root.windowsOn(id).length > 0;
    }

    // ── Windows ──────────────────────────────────────────────────────────────
    readonly property string activeTitle: root.isNiri ? Niri.focusedTitle : Hypr.Hyprland.activeToplevel?.title ?? ""

    // The app of one of windowsOn's.
    function appIdOf(w) {
        return root.isNiri ? w?.appId ?? "" : w?.wayland?.appId || w?.lastIpcObject?.class || "";
    }

    // ── Screens ──────────────────────────────────────────────────────────────
    readonly property string focusedScreenName: root.isNiri ? Niri.focusedOutput : Hypr.Hyprland.focusedMonitor?.name ?? ""
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === root.focusedScreenName) ?? Quickshell.screens[0]

    // Nothing of the desktop shows on a screen but the gaps: a window is
    // tiled or fullscreen there (on niri, columns enough to fill it, and its
    // overview closed). Floating ones don't count.
    function covered(screen) {
        if (root.isNiri) {
            if (Niri.overviewOpen)
                return false;
            const columns = {};
            for (const w of Niri.windowsShownOn(screen.name)) {
                if (!w.floating)
                    columns[w.column] = Math.max(columns[w.column] ?? 0, w.width);
            }
            return Object.values(columns).reduce((a, b) => a + b, 0) >= screen.width * 0.9;
        }
        const ws = Hypr.Hyprland.monitorFor(screen)?.activeWorkspace ?? null;
        return !!ws && (ws.hasFullscreen || Hyprland.windowList.some(w => w.workspace?.id === ws.id && !w.floating));
    }
}
