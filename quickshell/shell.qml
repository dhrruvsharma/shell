import QtQuick
import Quickshell
import qs.modules.network
import qs.modules.control
import qs.modules.calendar
import qs.modules.media
import qs.modules.bar
import qs.modules.system
import qs.modules.switcher
import Quickshell.Io
import qs.services as Services
import qs.components
import qs.Osd
import Quickshell.Wayland
import qs.modules.launcher
import qs.modules.wallpaper
import qs.modules.manga
import qs.modules.novel
import qs.modules.anime
import qs.modules.workspacedisc
import qs.modules.expose
import qs.modules.cava
import qs.aikira
import qs.modules.clipboard
import qs.modules.notepad
import qs.modules.ollama
import qs.modules.power
import qs.modules.github
import qs.modules.avatar
import qs.modules.updates
import qs.modules.lockthemes
import qs.modules.desktoptheme
import qs.modules.desktopwidgets
import qs.modules.pet
import qs.modules.keybinds
import qs.modules.customizer
import qs.modules.screenshot
import qs.modules.sharepicker
import qs.modules.edgeline
import qs.modules.panorama

ShellRoot {
    id: root

    // This instance owns the compositor side of desktop themes and writes
    // Firefox's stylesheets (the lock screen instance only reads the choice).
    Component.onCompleted: {
        // Each only does anything while its feature is on (services/Features).
        Services.DesktopTheme.manageWindows = Qt.binding(() => Services.Features.windowStyling)
        Services.DesktopTheme.manageEffects = Qt.binding(() => Services.Features.desktopEffects)
        Services.WindowLook.manage = Qt.binding(() => Services.Features.windowStyling)
        Services.FirefoxTheme.main = true
        // The panorama's runtime binds, swipe and animation (services/Panorama):
        // nothing's touched until its own setting is something other than
        // Hyprland's slide.
        Services.Panorama.manage = Services.Compositor.canRouteSwitches
        // Takes `expose` calls: on niri nothing else here needs it, and a
        // service is only made once something does.
        Services.ExposeState.open
        // A night light left on comes back with the shell.
        // Night-light restoration deferred during testing
        // DNS set from the edge line is kept an eye on (a notification if
        // it stops answering).
        Services.Dns.watch = false
        // Isolated clipboard history (Omarchy test branch).
        Services.ClipboardHistory.start()
    }

    // The control centre's ways into the other panels.
    function openFromControlCenter(which) {
        if (which === "wifi" || which === "bluetooth") {
            root.openerAction(which === "wifi" ? "network" : "bluetooth", "open", null)
        } else if (which === "themes") {
            lockThemesLoader.ensure().openTab("desktop")
        } else if (which === "avatar") {
            const picker = avatarLoader.ensure()
            if (!picker.opened)
                picker.open()
        }
    }

    // The edge line's ways into the other panels (its spine and the
    // system tile: in minimal mode there's no bar to reach them from).
    function openFromEdgeLine(what) {
        if (what === "launcher") {
            root.openLauncher("", false)
        } else if (what === "power") {
            if (!powerMenu.visible)
                powerMenu.open()
        } else if (what === "controlCenter") {
            if (!controlCenterLoader.active)
                controlCenterLoader.active = true
            controlCenterLoader.item.opened = true
        } else if (what === "wallpaper") {
            if (!wallpaperLoader.active)
                wallpaperLoader.active = true
            if (!wallpaperLoader.item.visible)
                wallpaperLoader.item.open()
        } else if (what === "themes") {
            lockThemesLoader.ensure().openTab("desktop")
        } else if (what === "customizer" || what.startsWith("customizer:")) {
            root.openCustomizer(what.slice("customizer:".length))
        } else if (what === "clipboard") {
            if (!clipboardLoader.active)
                clipboardLoader.active = true
            if (!clipboardLoader.item.visible)
                clipboardLoader.item.open()
        } else if (what === "keybinds") {
            root.openKeybinds()
        } else if (what === "notepad") {
            notepadLoader.ensure().open()
        } else if (what === "network" || what === "bluetooth") {
            root.openFromControlCenter(what === "network" ? "wifi" : "bluetooth")
        } else if (what === "updates") {
            root.openerAction("updates", "open", null)
        }
    }

    // The keybinds manager; on niri, niri's own list of its binds.
    function openKeybinds() {
        if (!Services.Compositor.canEditBinds) {
            Services.Niri.action("ShowHotkeyOverlay")
            return
        }
        if (!keybindsLoader.active)
            keybindsLoader.active = true
        if (!keybindsLoader.item.visible)
            keybindsLoader.item.open()
    }

    // Monitor-aware App Launcher (Omarchy test branch).
    // Each connected output owns a lightweight LauncherWindow. Its scenes
    // remain lazy, and at most one launcher is open. Never move a live
    // launcher or the shared home window to another display.
    property string launcherMonitorName: ""

    function launcherFor(name) {
        if (!name || !root.outputNamed(name))
            return null;
        for (const win of widgetPopupWindows.instances) {
            if (win.modelData && win.modelData.name === name)
                return win.launcherItem || null;
        }
        return null;
    }

    readonly property var activeLauncher: root.launcherFor(root.launcherMonitorName)
    readonly property bool launcherOpen: root.activeLauncher !== null
        && root.activeLauncher.isOpen

    function launcherOn(name) {
        return root.launcherOpen && root.launcherMonitorName === name;
    }

    readonly property bool launcherOutputGone: root.launcherMonitorName !== ""
        && !root.outputNamed(root.launcherMonitorName)
    onLauncherOutputGoneChanged: {
        if (root.launcherOutputGone)
            root.launcherMonitorName = "";
    }

    function closeLauncher() {
        if (root.activeLauncher)
            root.activeLauncher.close();
    }

    function openLauncher(monitorName, toggle) {
        // The original edge and IPC entry points keep their home output.
        // A bar click explicitly names its own output.
        const name = monitorName || Services.HomeOutput.name;
        const next = root.launcherFor(name);
        if (!next)
            return;
        const current = root.activeLauncher;
        if (next === current && next.isOpen && !next.closing) {
            if (toggle)
                next.close();
            return;
        }
        root.closeBarPopups("launcher");
        // Switching displays discards the old scene, not the new output's
        // focus. Normal same-output closes retain the developer's animation.
        if (current && current !== next && current.isOpen)
            current.closed();
        root.launcherMonitorName = name;
        next.open();
    }

    // The customizer's book (SUPER+I; SUPER+B and the gear on the bar open
    // it at the bar): `where` is a chapter or spread, "" for where it was.
    // Monitor-aware Settings book (Omarchy test branch).
    // Settings output recovery (Omarchy test branch).
    property string customizerMonitorName: ""

    // Never fall back to a disconnected QsScreen retained by the old
    // shared panel. Resolve names against the current connected outputs.
    function defaultCustomizerOutput() {
        return Services.HomeOutput.screen;
    }
    readonly property var customizerOutput: root.outputNamed(root.customizerMonitorName)
        || root.defaultCustomizerOutput()

    // All outputs use the fixed per-output popup hosts, including the laptop.
    // The legacy shared window is no longer a visual host for Settings.
    readonly property var customizerHost: {
        const output = root.customizerOutput;
        if (!output)
            return null;
        for (const win of widgetPopupWindows.instances) {
            if (win.modelData && win.modelData.name === output.name)
                return win.popupHost;
        }
        return null;
    }

    // If the output disappears, discard the old book rather than leaving a
    // highlighted gear or invisible window with keyboard focus. Normal
    // closes still use the original page-turn and fade animations.
    function resetCustomizer() {
        closeCustomizerTimer.stop();
        Services.Customizer.opened(false);
        customizerLoader.active = false;
        root.customizerMonitorName = "";
    }

    readonly property bool customizerOutputGone: root.customizerMonitorName !== ""
        && !root.outputNamed(root.customizerMonitorName)
    onCustomizerOutputGoneChanged: {
        if (root.customizerOutputGone)
            root.resetCustomizer();
    }

    // Variants can replace a host during a display reconfiguration. Allow
    // one event-loop turn for rebuilding; never keep a book on a lost host.
    onCustomizerHostChanged: {
        if (!root.customizerHost && customizerLoader.active) {
            Qt.callLater(() => {
                if (!root.customizerHost && customizerLoader.active)
                    root.resetCustomizer();
            });
        }
    }

    function selectCustomizerOutput(monitorName) {
        const output = root.outputNamed(monitorName);
        if (output) {
            root.customizerMonitorName = output.name;
        } else if (!Services.Customizer.open) {
            const fallback = root.defaultCustomizerOutput();
            root.customizerMonitorName = fallback ? fallback.name : "";
        }
    }

    function prepareCustomizer(monitorName) {
        root.closeLauncher();
        // Recover any orphaned open flag before processing another click.
        if (Services.Customizer.open
            && (!customizerLoader.item || !customizerLoader.item.visible
                || !root.customizerHost))
            root.resetCustomizer();

        root.selectCustomizerOutput(monitorName);
        if (!root.customizerHost) {
            root.resetCustomizer();
            return false;
        }
        if (!customizerLoader.active)
            customizerLoader.active = true;
        if (!customizerLoader.item) {
            root.resetCustomizer();
            return false;
        }
        return true;
    }

    function toggleCustomizer(where, monitorName) {
        const requestedOutput = root.outputNamed(monitorName);
        const moving = Services.Customizer.open && requestedOutput
            && root.customizerOutput && requestedOutput.name !== root.customizerOutput.name;
        if (!root.prepareCustomizer(monitorName))
            return;
        if (moving) {
            customizerLoader.item.open(where);
            customizerLoader.item.forceActiveFocus();
        } else {
            // Same monitor: preserve the original chapter/toggle behaviour.
            customizerLoader.item.toggle(where);
        }
    }

    function openCustomizer(where, monitorName) {
        if (root.prepareCustomizer(monitorName))
            customizerLoader.item.open(where);
    }

    Connections {
        target: Services.Customizer
        function onRequested(where, monitorName) {
            root.toggleCustomizer(where, monitorName)
        }
        // The book hands over to another panel, and closes behind it.
        function onPanelRequested(which) {
            if (customizerLoader.item)
                customizerLoader.item.close()
            if (which === "themes")
                lockThemesLoader.ensure().openTab("desktop")
            else if (which === "lockscreen")
                lockThemesLoader.ensure().openTab("lock")
            else if (which === "widgets")
                lockThemesLoader.ensure().openTab("widgets")
            else if (which === "cava")
                cavaWidget.edit()
            else if (which === "wallpaper") {
                if (!wallpaperLoader.active)
                    wallpaperLoader.active = true
                if (!wallpaperLoader.item.visible)
                    wallpaperLoader.item.open()
            }
        }
    }

    // How things open, on hover or a click (services/Opening, set in the
    // customizer): it asks, these do it.
    // Bar popup dismissal (Omarchy test branch).
    readonly property bool edgeBarPopupOpen: Services.EdgeLine.open
        && Services.EdgeLine.barPopup !== ""
    readonly property bool barPopupOpen: root.edgeBarPopupOpen
        || Services.Opening.popupTargets.some(id => root.openNow[id] === true)
    readonly property bool barPopupWantsKeyboard:
        Services.Opening.popupTargets.some(id => id !== "calendar"
            && root.openNow[id] === true && Services.Opening.wantsPopupKeyboard(id))

    // Monitor-aware bar popups (Omarchy test branch).
    function outputNamed(name) {
        return Quickshell.screens.find(s => s.name === name) || null;
    }

    function selectPopupOutput(name) {
        const screen = root.outputNamed(name) || Services.HomeOutput.screen;
        Services.Opening.popupMonitorName = screen ? screen.name : "";
    }

    readonly property var popupOutput: root.outputNamed(Services.Opening.popupMonitorName)
        || Services.HomeOutput.screen
    property string calendarPopupMonitor: ""
    readonly property var popupHost: {
        const output = root.popupOutput;
        if (!output)
            return null;
        for (const win of widgetPopupWindows.instances) {
            if (win.modelData && win.modelData.name === output.name)
                return win.popupHost;
        }
        return null;
    }
    readonly property bool popupContentsNeeded: mediaPanelLoader.active
        || systemPanel.visible
        || (updatesLoader.item !== null && updatesLoader.item.visible)
        || networkPanelLoader.active || weatherPanelLoader.active
        || (quickPaneLoader.item !== null && quickPaneLoader.item.visible)
    readonly property bool anyPanelUp: rootPanel.needed || root.barPopupOpen || root.popupContentsNeeded
        || customizerLoader.active || root.launcherOpen
    onAnyPanelUpChanged: Services.Panorama.panelsUp = root.anyPanelUp
    readonly property bool widgetPopupsBusy: root.barPopupOpen || root.popupContentsNeeded
    onWidgetPopupsBusyChanged: {
        // Keep the origin through close animations, then forget it.
        if (!root.widgetPopupsBusy)
            Qt.callLater(() => {
                if (!root.widgetPopupsBusy)
                    Services.Opening.popupMonitorName = "";
            });
    }

    // A removed output must not leave an invisible popup grabbing focus.
    readonly property bool popupOutputGone: Services.Opening.popupMonitorName !== ""
        && !root.outputNamed(Services.Opening.popupMonitorName)
    onPopupOutputGoneChanged: {
        if (root.popupOutputGone) {
            root.dismissBarPopups();
            Services.Opening.popupMonitorName = "";
        }
    }

    function routeEdgeBarPopup() {
        if (Services.EdgeLine.barPopup !== "")
            root.selectPopupOutput("");
        root.closeBarPopups("edgeline");
    }

    function closeBarPopups(exceptId) {
        Services.Opening.cancelBarDwell();
        for (const id of Services.Opening.popupTargets) {
            // Wi-Fi and Bluetooth are two tabs of the same panel.
            const sharedNetwork = (exceptId === "network" || exceptId === "bluetooth")
                && (id === "network" || id === "bluetooth");
            if (id !== exceptId && !sharedNetwork && root.openNow[id] === true)
                root.openerAction(id, "close", null);
        }
        if (exceptId !== "edgeline" && root.edgeBarPopupOpen)
            Services.EdgeLine.setOpen(false);
    }

    function dismissBarPopups() {
        root.closeBarPopups("");
    }

    // Configurable right-edge action (Omarchy test branch).
    // All of these use their existing instances, not new panel windows.
    // The notifications panel is monitor-aware, but this edge belongs to home.
    function rightEdgeOpen(which) {
        if (which === "github")
            return ghPopout.opened;
        if (which === "clipboard")
            return clipboardLoader.item !== null && clipboardLoader.item.visible;
        if (which === "controlCenter")
            return controlCenterLoader.item !== null && controlCenterLoader.item.opened;
        if (which === "notifications")
            return quickPaneLoader.item !== null && quickPaneLoader.item.opened
                && quickPaneLoader.item.paneId === "notifications"
                && Services.Opening.popupMonitorName === Services.HomeOutput.name;
        return false;
    }

    function openRightEdge(action) {
        const which = Services.Opening.rightAction;
        if (which === "disabled" || !Services.HomeOutput.screen)
            return;
        const isOpen = root.rightEdgeOpen(which);
        const want = action === "toggle" ? !isOpen : action === "open";
        if (which === "notifications") {
            // Use the regular notification routing and dismissal logic.
            // A popup on another monitor moves home, rather than closing.
            if (want || isOpen)
                root.openerAction("notifications", want ? "open" : "close",
                    { monitorName: Services.HomeOutput.name });
            return;
        }
        if (want) {
            root.closeLauncher();
            root.closeBarPopups("github");
        }
        if (which === "github") {
            ghPopout.opened = want;
        } else if (which === "clipboard") {
            if (want) {
                closeClipboardTimer.stop();
                if (!clipboardLoader.active)
                    clipboardLoader.active = true;
                if (clipboardLoader.item && !clipboardLoader.item.visible)
                    clipboardLoader.item.open();
            } else if (isOpen) {
                clipboardLoader.item.close();
            }
        } else if (which === "controlCenter") {
            if (want) {
                closeControlCenterTimer.stop();
                if (!controlCenterLoader.active)
                    controlCenterLoader.active = true;
                if (controlCenterLoader.item)
                    controlCenterLoader.item.opened = true;
            } else if (isOpen) {
                controlCenterLoader.item.opened = false;
            }
        }
    }

    function openerAction(target, action, arg) {
        const want = isOpen => action === "toggle" ? !isOpen : action === "open"
        if (target === "github") {
            root.openRightEdge(action)
            return
        }
        if (target === "launcher") {
            if (action === "close")
                root.closeLauncher()
            else
                root.openLauncher(arg ? arg.monitorName : "", action === "toggle")
            return
        }
        if ((Services.Opening.popupTargets.includes(target) || Services.Opening.edgeTargets.includes(target))
            && want(root.openNow[target] === true)) {
            root.closeLauncher()
            if (Services.Opening.popupTargets.includes(target)) {
                root.selectPopupOutput(arg ? arg.monitorName : "");
                if (target === "calendar")
                    root.calendarPopupMonitor = Services.Opening.popupMonitorName;
            }
            root.closeBarPopups(target)
        }
        if (target === "notes") {
            // Notepad edge trigger (Omarchy test branch).
            // Keep the saved "notes" opening preference; use the one
            // existing Notepad instance, regardless of the entry point.
            const isOpen = notepadLoader.item !== null && notepadLoader.item.visible
            if (want(isOpen)) {
                if (!isOpen)
                    notepadLoader.ensure().open()
            } else if (isOpen) {
                notepadLoader.item.close()
            }
        } else if (target === "calendar") {
            if (!want(Services.CalendarState.open))
                Services.CalendarState.close()
            else if (arg && arg.pos !== undefined && arg.length !== undefined)
                Services.CalendarState.openAt(arg.pos, arg.length)
            else
                Services.CalendarState.open = true
        } else if (target === "system") {
            systemPanel.opened = want(systemPanel.opened)
        } else if (target === "network" || target === "bluetooth") {
            const tab = target === "network" ? 0 : 1
            const panel = networkPanelLoader.item
            const isOpen = panel !== null && panel.opened && panel.currentTab === tab
            if (want(isOpen)) {
                if (!networkPanelLoader.active)
                    networkPanelLoader.active = true
                networkPanelLoader.item.currentTab = tab
                networkPanelLoader.item.opened = true
            } else if (panel) {
                panel.opened = false
            }
        } else if (target === "sound" || target === "notifications") {
            // Standalone bar controls (Omarchy test branch).
            const panel = quickPaneLoader.item
            if (panel) {
                const isOpen = panel.opened && panel.paneId === target
                if (want(isOpen)) {
                    panel.paneId = target
                    panel.opened = true
                } else if (isOpen) {
                    panel.opened = false
                }
            }
        } else if (target === "weather") {
            const isOpen = weatherPanelLoader.item !== null && weatherPanelLoader.item.opened
            if (want(isOpen)) {
                closeWeatherTimer.stop()
                weatherPanelLoader.active = true
                if (weatherPanelLoader.item)
                    weatherPanelLoader.item.opened = true
            } else if (weatherPanelLoader.item) {
                weatherPanelLoader.item.opened = false
            }
        } else if (target === "media") {
            const isOpen = mediaPanelLoader.item !== null && mediaPanelLoader.item.opened
            if (want(isOpen)) {
                closeTimer.stop()
                if (!mediaPanelLoader.active)
                    mediaPanelLoader.active = true
                mediaPanelLoader.item.opened = true
            } else if (mediaPanelLoader.item) {
                mediaPanelLoader.item.opened = false
            }
        } else if (target === "updates") {
            root.setUpdatesOpen(want(updatesLoader.item !== null && updatesLoader.item.opened))
        }
    }

    function setUpdatesOpen(open) {
        if (open) {
            updatesLoader.ensure().opened = true
            Services.Updates.refresh()
        } else if (updatesLoader.item) {
            updatesLoader.item.opened = false
        }
    }

    Connections {
        target: Services.Opening
        function onDismissRequested() {
            root.dismissBarPopups()
        }
        function onRequested(target, action, arg) {
            root.openerAction(target, action, arg)
        }
        function onRightActionChanged() {
            // The old GitHub-only panel must not linger when replaced.
            // Leave independent clipboard/control/notification openings alone.
            if (Services.Opening.rightAction !== "github" && ghPopout && ghPopout.opened)
                ghPopout.opened = false
        }
    }

    // What's open, for Opening (a peek that closes some other way is over).
    readonly property var openNow: ({
        edgeBarPopup: root.edgeBarPopupOpen ? Services.EdgeLine.barPopup : "",
        launcher: root.launcherOpen && !root.activeLauncher.closing,
        notes: notepadLoader.item !== null && notepadLoader.item.visible,
        github: root.rightEdgeOpen(Services.Opening.rightAction),
        calendar: Services.CalendarState.open,
        system: systemPanel.opened,
        network: networkPanelLoader.item !== null && networkPanelLoader.item.opened && networkPanelLoader.item.currentTab === 0,
        bluetooth: networkPanelLoader.item !== null && networkPanelLoader.item.opened && networkPanelLoader.item.currentTab === 1,
        sound: quickPaneLoader.item !== null && quickPaneLoader.item.opened
            && quickPaneLoader.item.paneId === "sound",
        notifications: quickPaneLoader.item !== null && quickPaneLoader.item.opened
            && quickPaneLoader.item.paneId === "notifications",
        weather: weatherPanelLoader.item !== null && weatherPanelLoader.item.opened,
        media: mediaPanelLoader.item !== null && mediaPanelLoader.item.opened,
        updates: updatesLoader.item !== null && updatesLoader.item.opened
    })
    onOpenNowChanged: Services.Opening.report(root.openNow)

    // A panel built when it opens and dropped once it has closed and
    // animated out, like the clipboard and keybinds: ensure() builds it and
    // returns the panel. The rest of the time it costs nothing.
    component LazyPanel: Loader {
        id: lazy
        active: false

        function ensure() {
            active = true
            return item
        }
        // For a call that may never show it (the lock themes' "lock now").
        function release() {
            unloadTimer.restart()
        }

        Timer {
            id: unloadTimer
            interval: 600
            // unless it was opened again in the meantime
            onTriggered: if (!lazy.item?.visible) lazy.active = false
        }
        Connections {
            target: lazy.item
            function onVisibleChanged() {
                if (lazy.item && !lazy.item.visible)
                    unloadTimer.restart()
            }
        }
    }

    // The wallpaper, with the desktop theme's layer over it.
    WallpaperLayer {}
    NotificationToasts {}
    // A screenshot opened from its notification (scripts/screenshot), over
    // everything while it's open.
    ScreenshotEditor {}
    // The screen-share picker, while an app is asking (scripts/share-picker;
    // Hyprland's portal).
    LazyLoader {
        active: Services.Compositor.canPickShares
        SharePicker {}
    }
    // Built for each opening, and dropped once it has animated out.
    LazyLoader {
        active: Services.CalendarState.open || calendarLinger.running
        CalendarWindow {
            screen: root.outputNamed(root.calendarPopupMonitor) || Services.HomeOutput.screen
        }
    }
    Timer {
        id: calendarLinger
        interval: 400
    }
    Connections {
        target: Services.CalendarState
        function onOpenChanged() {
            if (!Services.CalendarState.open)
                calendarLinger.restart()
        }
    }
    // Minimal mode (the edge line's) puts the desktop widgets away with the
    // bar. The disc hides itself instead of going: built again, it would
    // stack over the panels.
    LazyLoader {
        active: !Services.EdgeLine.minimal
        DesktopWidgetsLayer {}
    }
    // Off unless turned on (services/Features): the bar has the workspaces.
    // One disc, recreated on the selected home display.
    Variants {
        model: Quickshell.screens

        LazyLoader {
            id: discLoader
            required property var modelData

            active: Services.Features.workspaceDisc
                && Services.HomeOutput.name === modelData.name

            WorkspaceDiscWindow {
                screen: discLoader.modelData
            }
        }
    }
    // The grid of live windows (niri has its overview: services/ExposeState).
    LazyLoader {
        active: Services.Compositor.canPictureWindows
        Expose {}
    }
    // The workspaces on a strip round you, between switches and in the
    // overview (services/Panorama); built while either is wanted.
    LazyLoader {
        active: Services.Panorama.wanted
        PanoramaLayer {}
    }
    CavaWidget { id: cavaWidget }
    LazyLoader {
        active: Services.Compositor.canPictureWindows
        WindowSwitcher {}
    }
    Visualizer {
        id: visBottom
        anchorBottom: true
        visible: false
    }
    Visualizer {
        id: visTop
        anchorBottom: false
        visible: visBottom.visible
    }
    // Strips along the screen edges that open the launcher (the left edge),
    // the Notepad (the bottom edge) and the GitHub popout (the right
    // edge), on hover or on a click as services/Opening says. Each is a tiny
    // surface of its own, so the full-screen panel surface below can shrink
    // away while no panel is open. They stay on the screen's very edge,
    // where the pointer stops by itself. Adaptive edge triggers (Omarchy test branch).
    // Their thickness follows HomeOutput, but where the bar lies on that edge
    // keep its original two-pixel gap and click-only behaviour.
    // Declared before it: surfaces on one layer stack in creation order, and
    // the panels must cover the strips (rootPanel's mask leaves them out, so
    // they keep working while a panel is open, as when they lived inside it).
    component EdgeTrigger: PanelWindow {
        id: trigger

        // The edge strips must share the home display of their panels.
        // Do not keep the implicit output when the monitor is removed.
        screen: Services.HomeOutput.screen
        visible: Services.HomeOutput.screen !== null

        // What it opens (an Opening target); over the bar it opens on a
        // click either way.
        property string target: ""
        property bool overBar: false

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        // Out of the way while the workspace disc is dragged past.
        mask: Region {
            width: Services.WorkspaceDiscService.moving ? 0 : trigger.width
            height: trigger.height
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: if (!trigger.overBar) Services.Opening.entered(trigger.target, null)
            onExited: Services.Opening.left(trigger.target)
            onClicked: Services.Opening.clicked(trigger.target, null)

            Rectangle {
                anchors.fill: parent
                color: parent.containsMouse ? "#40FFFFFF" : "transparent"
                visible: parent.containsMouse
            }
        }
    }

    EdgeTrigger {
        id: notepadTrigger
        target: "notes"
        anchors.bottom: true
        overBar: Services.BarLayout.atBottom && Services.BarLayout.shown
        implicitWidth: 900
        implicitHeight: Services.HomeOutput.edgeThickness("bottom", overBar)
    }

    // The side strips stop short of a bottom bar.
    EdgeTrigger {
        id: githubTrigger
        target: "github"
        visible: Services.HomeOutput.screen !== null && Services.Opening.rightAction !== "disabled"
        anchors.right: true
        anchors.bottom: true
        margins.bottom: Services.BarLayout.reserveBottom
        overBar: Services.BarLayout.atRight && Services.BarLayout.shown
        // Also removes this strip's subtraction from the panel input masks.
        implicitWidth: Services.Opening.rightAction === "disabled" ? 0
            : Services.HomeOutput.edgeThickness("right", overBar)
        implicitHeight: 500
    }

    EdgeTrigger {
        id: launcherTrigger
        target: "launcher"
        anchors.left: true
        anchors.bottom: true
        margins.bottom: Services.BarLayout.reserveBottom
        overBar: Services.BarLayout.atLeft && Services.BarLayout.shown
        implicitWidth: Services.HomeOutput.edgeThickness("left", overBar)
        implicitHeight: 600
    }

    OsdWindow {}

    // Minimized readers wait as tabs on the edge they open from; a click
    // brings one back as it was left. Declared before rootPanel so an open
    // panel on the same edge covers them.
    function restoreReader(loader) {
        if (!loader.item)
            return
        // closing it next time unloads it
        loader.item.minimized = false
        loader.item.visible = true
    }

    MinimizedDock {
        side: "left"
        entries: [
            { item: mangaLoader.item, icon: "󰗚", restore: () => root.restoreReader(mangaLoader) },
            { item: animeLoader.item, icon: "󰻏", restore: () => root.restoreReader(animeLoader) }
        ]
    }

    MinimizedDock {
        side: "right"
        entries: [
            { item: novelLoader.item, icon: "󰘝", restore: () => root.restoreReader(novelLoader) }
        ]
    }

    PanelWindow {
        id: rootPanel
        // Shared home output (Omarchy test branch).
        // Explicitly rebind when the internal output is removed or returns.
        screen: Services.HomeOutput.screen
        visible: Services.HomeOutput.screen !== null

        // Whether any panel is up (or on its way out). While none is, the
        // surface shrinks to a pixel in the corner rather than being unmapped
        // (a new map would stack it over the bar and take keyboard focus):
        // its full-screen buffers cost GPU memory, and the compositor blends
        // it into every frame it draws. hypr/quickshell.lua turns Hyprland's
        // layer animation off for this namespace, or the panels would be
        // drawn growing out of the corner as the surface grows.
        WlrLayershell.namespace: "quickshell:panels"
        readonly property bool needed: ghPopout.visible
            || wallpaperLoader.active
            || controlCenterLoader.active
            || chatLoader.active
            || (mangaLoader.item !== null && mangaLoader.item.visible)
            || (novelLoader.item !== null && novelLoader.item.visible)
            || (animeLoader.item !== null && animeLoader.item.visible)
            || aikiraLoader.active
            || clipboardLoader.active
            || (notepadLoader.item !== null && notepadLoader.item.visible)
            || powerMenu.visible
            || (avatarLoader.item !== null && avatarLoader.item.visible)
            || (lockThemesLoader.item !== null && lockThemesLoader.item.visible)
            || keybindsLoader.active
        // Switches go plainly while a panel's up (it would be in the picture).
        readonly property real screenW: screen ? screen.width : 1920
        readonly property real screenH: screen ? screen.height : 1200

        exclusionMode: ExclusionMode.Ignore
        implicitHeight: needed ? screenH : 1
        implicitWidth: needed ? screenW : 1
        anchors {
            top: true
            bottom: needed
            left: true
            right: needed
        }
        color: "transparent"

        // The panels you type in as they open, until they start to close.
        readonly property bool typing: (wallpaperLoader.item !== null && wallpaperLoader.item.visible && !wallpaperLoader.item.closing)
            || (clipboardLoader.item !== null && clipboardLoader.item.visible)
            || (notepadLoader.item !== null && notepadLoader.item.visible)
            || (chatLoader.item !== null && chatLoader.item.visible)
            || (aikiraLoader.item !== null && aikiraLoader.item.visible)
            || (avatarLoader.item !== null && avatarLoader.item.visible)
            || (lockThemesLoader.item !== null && lockThemesLoader.item.visible)
            || powerMenu.visible
        // niri only gives a surface that's already there the keyboard when
        // it's clicked or claims it (Compositor.focusNeedsClaim), and would
        // give it to this one for being there as the shell starts. So there
        // these panels claim it; the others (network, media, the readers…)
        // have it once clicked.
        WlrLayershell.keyboardFocus: !Services.Compositor.focusNeedsClaim ? WlrKeyboardFocus.OnDemand
            : !needed ? WlrKeyboardFocus.None
            : typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        // The panels, laid out on the whole screen whatever the surface's
        // size at the moment (it grows from and shrinks to the top-left
        // corner, so nothing moves).
        Item {
            id: panelParking
            width: rootPanel.screenW
            height: rootPanel.screenH

            // The customizer's book, built for each opening like the
            // keybinds. The bar stays above its scrim (it isn't in the bar's
            // coveredByPanel), so what's set shows on the bar itself and the
            // bar can still be used; it comes first here, so a panel opened
            // from it or the bar meanwhile (themes, system, media…) comes up
            // over it.
            Loader {
                id: customizerLoader
                parent: root.customizerHost || panelParking
                // The book stays below widget popups on every output.
                z: -1
                active: false
                anchors.fill: parent
                focus: true
                sourceComponent: Customizer {}
            }

            Item {
                id: widgetPopupContent
                parent: root.popupHost || panelParking
                width: parent ? parent.width : 1
                height: parent ? parent.height : 1
                visible: root.popupHost !== null
                // A transparent dismissal surface, below the actual popup content.
                // Keep the bar accessible for switching/toggling widgets.
                MouseArea {
                    id: barPopupDismissArea
                    anchors.fill: parent
                    anchors.topMargin: Services.BarLayout.atTop && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.bottomMargin: Services.BarLayout.atBottom && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.leftMargin: Services.BarLayout.atLeft && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.rightMargin: Services.BarLayout.atRight && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    visible: root.barPopupOpen
                    enabled: visible
                    acceptedButtons: Qt.AllButtons

                    function inside(item, mouse) {
                        if (!item || !item.visible)
                            return false;
                        return item.contains(item.mapFromItem(barPopupDismissArea, mouse.x, mouse.y));
                    }

                    onClicked: mouse => {
                        // The small panels may have non-interactive areas. A click
                        // there is not outside. Network and Weather have their own
                        // click-away scrims above this one.
                        if ((root.openNow.media && inside(mediaPanelLoader.item, mouse))
                            || (root.openNow.system && inside(systemPanel, mouse))
                            || (root.openNow.updates && inside(updatesLoader.item, mouse)))
                            return;
                        root.dismissBarPopups();
                    }
                }

                Shortcut {
                    sequence: "Escape"
                    context: Qt.WindowShortcut
                    enabled: root.barPopupOpen && !root.openNow.calendar
                        && !root.edgeBarPopupOpen
                    onActivated: root.dismissBarPopups()
                }

                // The media and system panels hang from the middle of the bar's
                // edge, the updates panel from its far end (the right end, or
                // the bottom of a standing bar).
                Loader {
                    id: mediaPanelLoader
                    active: false
                    x: Services.BarLayout.atLeft ? 0 : Services.BarLayout.atRight ? parent.width - width : (parent.width - width) / 2
                    y: Services.BarLayout.atBottom ? parent.height - height : Services.BarLayout.vertical ? (parent.height - height) / 2 : 0
                    sourceComponent: MediaPanel {
                        id: mediaPanel
                    }
                    focus: true
                }
                SystemPanel {
                    id: systemPanel
                    x: Services.BarLayout.atLeft ? 0 : Services.BarLayout.atRight ? parent.width - width : (parent.width - width) / 2
                    y: Services.BarLayout.atBottom ? parent.height - height : Services.BarLayout.vertical ? (parent.height - height) / 2 : 0
                }
                LazyPanel {
                    id: updatesLoader
                    x: Services.BarLayout.atLeft ? 0 : parent.width - width
                    y: Services.BarLayout.atTop ? 0 : parent.height - height
                    focus: true
                    sourceComponent: UpdatesPanel {}
                }
                // Lightweight wrapper; its actual pane is loaded only
                // while visible, so no duplicates of the underlying services.
                Loader {
                    id: quickPaneLoader
                    anchors.fill: parent
                    source: Qt.resolvedUrl("modules/edgeline/QuickPanePanel.qml")
                }
                Loader {
                    id: weatherPanelLoader
                    active: false
                    anchors.fill: parent
                    focus: true
                    source: Qt.resolvedUrl("modules/weather/WeatherPanel.qml")
                    onLoaded: if (item) item.opened = true
                }
                Loader {
                    id: networkPanelLoader
                    active: false
                    anchors.fill: parent
                    sourceComponent: NetworkPanel {
                        id: networkPanel
                    }
                }
            }

            // In the bottom-right corner, clear of a bottom bar (a right bar
            // drops beneath it); framed, inside the frame, out of its inner
            // side.
            GhPopout {
                id: ghPopout
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    bottomMargin: Services.BarLayout.reserveBottom
                    rightMargin: Services.BarLayout.atRight ? 0 : Services.BarLayout.reserveRight
                }
            }
            // The original NotesDrawer component is retained on disk;
            // the bottom edge opens the existing Notepad instead.

            Loader {
                id: wallpaperLoader
                active: false
                anchors.fill: parent
                sourceComponent: Wallpaper {}
                focus: true
            }

            Loader {
                active: false
                id: controlCenterLoader
                anchors.fill: parent
                sourceComponent: ControlCenter {
                    id: controlCenter
                    onPanelRequested: which => root.openFromControlCenter(which)
                }
                focus: true
            }
            Loader {
                active: false
                id: chatLoader
                anchors.centerIn: parent
                sourceComponent: OllamaChat{
                    id: ollamaChat
                }
                focus: true
            }
            Loader {
                active: false
                id: mangaLoader
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                sourceComponent: MangaReader{
                    id: mangaReader
                }
            }
            Loader {
                active: false
                id: novelLoader
                anchors {
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                }
                sourceComponent: NovelReader{
                    id: novelReaderReader
                }
            }
            Loader {
                active: false
                id: animeLoader
                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                sourceComponent: AnimePanel{
                    id: animePlayer
                }
            }

            Loader {
                active: false
                id: aikiraLoader
                anchors.centerIn: parent
                sourceComponent: Aikira {
                    id: aikiraChat
                }
                focus: true
            }

            // Built for each opening (the emoji and kaomoji lists, the history
            // and its thumbnails stayed in memory behind the closed panel), on
            // the tab it was last left on.
            Loader {
                id: clipboardLoader
                active: false
                anchors.fill: parent
                focus: true

                property int lastTab: 0

                sourceComponent: ClipboardManager {
                    currentTab: clipboardLoader.lastTab
                    onCurrentTabChanged: clipboardLoader.lastTab = currentTab
                }
            }

            LazyPanel {
                id: notepadLoader
                anchors.fill: parent
                sourceComponent: NotepadPanel {}
            }

            PowerMenu {
                id: powerMenu
            }

            LazyPanel {
                id: avatarLoader
                anchors.fill: parent
                sourceComponent: AvatarPicker {}
            }

            LazyPanel {
                id: lockThemesLoader
                anchors.fill: parent
                sourceComponent: LockThemesPanel {}
            }

            // Built for each opening, like the clipboard: the keyboard, the
            // list and the apps' icons go again once it has closed.
            Loader {
                id: keybindsLoader
                active: false
                anchors.fill: parent
                focus: true
                sourceComponent: KeybindsPanel {}
            }

        }

        property bool altHeld: false

        mask: Region{
            Region{
                item: controlCenterLoader.item && controlCenterLoader.item.visible ? controlCenterLoader.item : null
            }
            Region {
                item: ghPopout
            }
            Region{
                item: wallpaperLoader.item && wallpaperLoader.item.visible ? wallpaperLoader.item : null
            }
            Region{
                item: chatLoader.active ? chatLoader : null
            }
            Region{
                item: mangaLoader.item && mangaLoader.item.visible ? mangaLoader.item : null
            }
            Region{
                item: novelLoader.item && novelLoader.item.visible ? novelLoader.item : null
            }
            Region{
                item: animeLoader.item && animeLoader.item.visible ? animeLoader.item : null
            }
            Region {
                item: aikiraLoader.active ? aikiraLoader : null
            }
            Region {
                // None while an entry is dragged out, so the drop reaches
                // the window underneath.
                item: clipboardLoader.item && clipboardLoader.item.visible && !clipboardLoader.item.dragging
                    ? clipboardLoader.item : null
            }
            Region {
                item: notepadLoader.item !== null && notepadLoader.item.visible ? notepadLoader.item : null
            }
            Region {
                item: powerMenu.visible ? powerMenu : null
            }
            Region {
                item: avatarLoader.item
            }
            Region {
                item: lockThemesLoader.item !== null && lockThemesLoader.item.visible ? lockThemesLoader.item : null
            }
            Region {
                item: keybindsLoader.item && keybindsLoader.item.visible ? keybindsLoader.item : null
            }
            // The edge strips stay with their own surfaces below.
            Region {
                intersection: Intersection.Subtract
                x: (rootPanel.screenW - notepadTrigger.implicitWidth) / 2
                y: rootPanel.screenH - notepadTrigger.implicitHeight
                width: notepadTrigger.implicitWidth
                height: notepadTrigger.implicitHeight
            }
            Region {
                intersection: Intersection.Subtract
                x: rootPanel.screenW - githubTrigger.implicitWidth
                y: rootPanel.screenH - Services.BarLayout.reserveBottom - githubTrigger.implicitHeight
                width: githubTrigger.implicitWidth
                height: githubTrigger.implicitHeight
            }
            Region {
                intersection: Intersection.Subtract
                x: 0
                y: rootPanel.screenH - Services.BarLayout.reserveBottom - launcherTrigger.implicitHeight
                width: launcherTrigger.implicitWidth
                height: launcherTrigger.implicitHeight
            }
        }
    }

    // One lightweight panel surface per output; only the originating
    // monitor hosts the shared widgets. The other surfaces accept outside
    // clicks while a bar popup is open, with no keyboard focus or reservation.
    Variants {
        id: widgetPopupWindows
        model: Quickshell.screens
        PanelWindow {
            id: popupWin
            required property var modelData
            screen: modelData
            readonly property bool ownsPopup: root.popupOutput !== null && modelData
                && root.popupOutput.name === modelData.name
            readonly property Item popupHost: host
            readonly property alias launcherItem: monitorLauncher
            readonly property bool homeLauncherUp: monitorLauncher.isOpen
                && modelData && modelData.name === Services.HomeOutput.name
            readonly property bool ownsCustomizer: root.customizerHost === host
            readonly property bool bookVisible: ownsCustomizer && customizerLoader.item !== null
                && customizerLoader.item.visible
            readonly property bool needed: root.barPopupOpen
                || (ownsPopup && root.popupContentsNeeded)
                || (ownsCustomizer && customizerLoader.active)
                || monitorLauncher.isOpen
            readonly property real screenW: modelData ? modelData.width : 1
            readonly property real screenH: modelData ? modelData.height : 1

            WlrLayershell.namespace: "quickshell:panels"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: monitorLauncher.isOpen && !monitorLauncher.closing
                ? WlrKeyboardFocus.Exclusive
                : ownsPopup && root.barPopupWantsKeyboard
                ? WlrKeyboardFocus.Exclusive
                : bookVisible && !root.barPopupOpen && Services.Compositor.focusNeedsClaim
                    ? WlrKeyboardFocus.Exclusive
                : bookVisible || (ownsPopup && root.popupContentsNeeded)
                    ? WlrKeyboardFocus.OnDemand
                : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            implicitWidth: needed ? screenW : 1
            implicitHeight: needed ? screenH : 1
            anchors {
                top: true
                left: true
                bottom: popupWin.needed
                right: popupWin.needed
            }

            Item {
                id: host
                width: popupWin.screenW
                height: popupWin.screenH

                LauncherWindow {
                    id: monitorLauncher
                    visible: isOpen
                    z: 100
                }

                MouseArea {
                    id: otherOutputDismiss
                    anchors.fill: parent
                    anchors.topMargin: Services.BarLayout.atTop && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.bottomMargin: Services.BarLayout.atBottom && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.leftMargin: Services.BarLayout.atLeft && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    anchors.rightMargin: Services.BarLayout.atRight && Services.BarLayout.shown ? Services.BarLayout.size : 0
                    visible: root.barPopupOpen && !popupWin.ownsPopup
                    enabled: visible
                    acceptedButtons: Qt.AllButtons
                    onClicked: root.dismissBarPopups()
                }
            }
            mask: Region {
                Region {
                    item: monitorLauncher.isOpen ? monitorLauncher : null
                }
                Region {
                    item: popupWin.bookVisible ? customizerLoader.item : null
                }
                Region {
                    item: otherOutputDismiss.visible ? otherOutputDismiss : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && barPopupDismissArea.visible
                        ? barPopupDismissArea : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && mediaPanelLoader.active
                        ? mediaPanelLoader : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && systemPanel.visible ? systemPanel : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && networkPanelLoader.item
                        && networkPanelLoader.item.visible ? networkPanelLoader.item : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && quickPaneLoader.item
                        && quickPaneLoader.item.visible ? quickPaneLoader.item.inputCard : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && weatherPanelLoader.item
                        && weatherPanelLoader.item.visible ? weatherPanelLoader.item : null
                }
                Region {
                    item: popupWin.ownsPopup && root.popupHost === host && updatesLoader.item
                        && updatesLoader.item.opened ? updatesLoader.item : null
                }
                // Only the home display has the original edge triggers.
                // Keep their input strips reachable while its launcher is up.
                Region {
                    intersection: Intersection.Subtract
                    x: (popupWin.screenW - notepadTrigger.implicitWidth) / 2
                    y: popupWin.screenH - notepadTrigger.implicitHeight
                    width: popupWin.homeLauncherUp ? notepadTrigger.implicitWidth : 0
                    height: notepadTrigger.implicitHeight
                }
                Region {
                    intersection: Intersection.Subtract
                    x: popupWin.screenW - githubTrigger.implicitWidth
                    y: popupWin.screenH - Services.BarLayout.reserveBottom - githubTrigger.implicitHeight
                    width: popupWin.homeLauncherUp ? githubTrigger.implicitWidth : 0
                    height: githubTrigger.implicitHeight
                }
                Region {
                    intersection: Intersection.Subtract
                    x: 0
                    y: popupWin.screenH - Services.BarLayout.reserveBottom - launcherTrigger.implicitHeight
                    width: popupWin.homeLauncherUp ? launcherTrigger.implicitWidth : 0
                    height: launcherTrigger.implicitHeight
                }
            }
        }
    }

    // The bar, on the screen edge Services.BarLayout.edge says (drag it by an
    // empty stretch to another one): its own surface, plus a sliver holding
    // its exclusive zone (modules/bar/Bar.qml). Declared after rootPanel so
    // it stacks above it on the Top layer. While any of the panels below is
    // open the bar drops beneath them; the network panel joins them when
    // the bar stands on the left or right, and the GitHub/timer popout when
    // it stands on the right, where they come out over the bar.
    // A panel is up over the bar's part of the screen: the bar drops
    // beneath it, and so does the edge line (unless it's open).
    readonly property bool panelOver: (Services.BarLayout.vertical && networkPanelLoader.item !== null && networkPanelLoader.item.visible)
        || (Services.BarLayout.vertical && weatherPanelLoader.item !== null && weatherPanelLoader.item.visible)
        || (Services.BarLayout.atRight && ghPopout.visible)
        || (wallpaperLoader.item !== null && wallpaperLoader.item.visible)
        || chatLoader.active
        || (mangaLoader.item !== null && mangaLoader.item.visible)
        || (novelLoader.item !== null && novelLoader.item.visible)
        || (animeLoader.item !== null && animeLoader.item.visible)
        || aikiraLoader.active
        || (clipboardLoader.item !== null && clipboardLoader.item.visible)
        || (notepadLoader.item !== null && notepadLoader.item.visible)
        || powerMenu.visible
        || (avatarLoader.item !== null && avatarLoader.item.visible)
        || (lockThemesLoader.item !== null && lockThemesLoader.item.visible)
        || (keybindsLoader.item !== null && keybindsLoader.item.visible)

    LazyLoader {
        active: !Services.EdgeLine.minimal
        // One bar and one exclusive-zone surface for every connected output.
        Variants {
            model: Quickshell.screens
            Bar {
                required property var modelData
                outputScreen: modelData
                coveredByPanel: root.panelOver || root.launcherOn(modelData.name)
            }
        }
    }

    // The bar's form "frame": the strip carried on round the rest of the
    // screen (modules/bar/BarFrame), on the Bottom layer under the panels,
    // with the room it takes on those edges. Gone with the bar in minimal
    // mode.
    LazyLoader {
        active: Services.StripShape.framed
        Variants {
            model: Quickshell.screens
            BarFrame {
                required property var modelData
                outputScreen: modelData
            }
        }
    }

    // The edge line (modules/edgeline): a line on a screen border that opens
    // into a strip of the shell's things and their tiles; in minimal mode
    // it's all there is. After the bar, so it stays above it.
    LazyLoader {
        active: Services.EdgeLine.enabled
        EdgeLineWindow {
            // One persistent line, on the same connected output as the
            // shell panels it opens. Never follow individual widget clicks.
            screen: Services.HomeOutput.screen
            visible: Services.HomeOutput.screen !== null
            covered: root.panelOver || root.launcherOn(Services.HomeOutput.name)
        }
    }

    // What the edge line opens that lives elsewhere.
    Connections {
        target: Services.EdgeLine
        function onOpenChanged() {
            if (Services.EdgeLine.open)
                root.routeEdgeBarPopup()
        }
        function onBarPopupChanged() {
            if (Services.EdgeLine.open && Services.EdgeLine.barPopup !== "")
                root.routeEdgeBarPopup()
        }
        function onRequested(what) {
            root.openFromEdgeLine(what)
        }
    }

    // The bar pet's hub and speech bubble (the pet itself lives in TopBar).
    // Both are windows only while they're showing.
    PetHub {}
    PetBubble {}

    Connections {
        target: mediaPanelLoader.item
        function onOpenedChanged() {
            if (!mediaPanelLoader.item.opened) {
                closeTimer.start()
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 600
        onTriggered: mediaPanelLoader.active = false
    }

    Timer {
        id: closeChatTimer
        interval: 600
        onTriggered: chatLoader.active = false
    }

    Connections {
        target: chatLoader.item
        function onVisibleChanged() {
            if (chatLoader.item && !chatLoader.item.visible) {
                closeChatTimer.start()
            }
        }
    }

    Timer {
        id: closeMangaTimer
        interval: 600
        // unless it was reopened or minimized in the meantime
        onTriggered: if (!mangaLoader.item?.visible && !mangaLoader.item?.minimized) mangaLoader.active = false
    }

    Connections {
        target: mangaLoader.item
        function onVisibleChanged() {
            if (mangaLoader.item && !mangaLoader.item.visible && !mangaLoader.item.minimized) {
                closeMangaTimer.start()
            }
        }
    }

    Timer {
        id: closeNovelTimer
        interval: 600
        // unless it was reopened or minimized in the meantime
        onTriggered: if (!novelLoader.item?.visible && !novelLoader.item?.minimized) novelLoader.active = false
    }

    Connections {
        target: novelLoader.item
        function onVisibleChanged() {
            if (novelLoader.item && !novelLoader.item.visible && !novelLoader.item.minimized) {
                closeNovelTimer.start()
            }
        }
    }

    Timer {
        id: closeAnimeTimer
        interval: 600
        // unless it was reopened or minimized in the meantime
        onTriggered: if (!animeLoader.item?.visible && !animeLoader.item?.minimized) animeLoader.active = false
    }

    Connections {
        target: animeLoader.item
        function onVisibleChanged() {
            if (animeLoader.item && !animeLoader.item.visible && !animeLoader.item.minimized) {
                closeAnimeTimer.start()
            }
        }
    }

    Timer {
        id: closeWeatherTimer
        interval: 400
        onTriggered: if (!weatherPanelLoader.item?.opened) weatherPanelLoader.active = false
    }

    Connections {
        target: weatherPanelLoader.item
        function onOpenedChanged() {
            if (weatherPanelLoader.item?.opened)
                closeWeatherTimer.stop()
            else
                closeWeatherTimer.restart()
        }
    }

    Timer {
        id: closeNetworkTimer
        interval: 600
        // unless it was opened again in the meantime
        onTriggered: if (!networkPanelLoader.item?.opened) networkPanelLoader.active = false
    }

    Connections {
        target: networkPanelLoader.item
        function onOpenedChanged() {
            if (networkPanelLoader.item && !networkPanelLoader.item.opened) {
                closeNetworkTimer.start()
            }
        }
    }

    // bluetoothd wants an answer (a pairing code, a device asking to
    // connect): bring up the Bluetooth tab, where the question is.
    Connections {
        target: Services.Bluetooth
        function onRequestArrived() {
            if (!networkPanelLoader.active)
                networkPanelLoader.active = true
            const panel = networkPanelLoader.item
            if (!panel)
                return
            panel.currentTab = 1
            panel.opened = true
        }
    }

    Timer {
        id: closeWallpaperTimer
        interval: 600
        // unless it was opened again in the meantime
        onTriggered: if (!wallpaperLoader.item?.visible) wallpaperLoader.active = false
    }

    Connections {
        target: wallpaperLoader.item
        function onVisibleChanged() {
            if (wallpaperLoader.item && !wallpaperLoader.item.visible) {
                closeWallpaperTimer.start()
            }
        }
    }

    Timer {
        id: closeControlCenterTimer
        interval: 600
        onTriggered: controlCenterLoader.active = false
    }

    Connections {
        target: controlCenterLoader.item
        function onOpenedChanged() {
            if (controlCenterLoader.item && !controlCenterLoader.item.opened) {
                closeControlCenterTimer.start()
            }
        }
    }

    IpcHandler {
        target: "mediaPanel"

        function toggle(): void {
            if (!mediaPanelLoader.active) {
                mediaPanelLoader.active = true
                mediaPanelLoader.item.opened = true
            } else {
                mediaPanelLoader.item.opened = !mediaPanelLoader.item.opened
            }
        }
    }

    IpcHandler {
        target: "mangaReader"

        function toggle(): void {
            if (!mangaLoader.active) {
                mangaLoader.active = true
                mangaLoader.item.visible = true
            } else if (mangaLoader.item.visible) {
                mangaLoader.item.visible = false
            } else {
                root.restoreReader(mangaLoader)
            }
        }
    }

    IpcHandler {
        target: "novelReader"

        function toggle(): void {
            if (!novelLoader.active) {
                novelLoader.active = true
                novelLoader.item.visible = true
            } else if (novelLoader.item.visible) {
                novelLoader.item.visible = false
            } else {
                root.restoreReader(novelLoader)
            }
        }
    }

    IpcHandler {
        target: "animePlayer"

        function toggle(): void {
            if (!animeLoader.active) {
                animeLoader.active = true
                animeLoader.item.visible = true
            } else if (animeLoader.item.visible) {
                animeLoader.item.visible = false
            } else {
                root.restoreReader(animeLoader)
            }
        }
    }

    IpcHandler {
        target: "networkPanel"

        function changeVisible(tab: string): void {
            if (!networkPanelLoader.active)
                networkPanelLoader.active = true

            const panel = networkPanelLoader.item
            if (!panel)
                return

            if (panel.opened) {
                panel.opened = false
                return
            }

            if (tab === "wifi")
                panel.currentTab = 0
            else if (tab === "bluetooth")
                panel.currentTab = 1

            if (tab !== undefined)
                panel.opened = true
            else
                panel.opened = !panel.opened
        }
    }

    IpcHandler {
        target: "controlCenter"
        function changeVisible(): void {
            if (!controlCenterLoader.active) {
                controlCenterLoader.active = true
                controlCenterLoader.item.opened = true
            } else {
                controlCenterLoader.item.opened = !controlCenterLoader.item.opened
            }
        }
    }

    // Do not disturb: toasts held back (all but critical ones), the
    // notifications still kept for the control centre.
    IpcHandler {
        target: "notifications"
        function toggleDnd(): void {
            Services.Notification.toggleDnd()
        }
        function setDnd(on: bool): void {
            Services.Notification.setDnd(on)
        }
        function clear(): void {
            Services.Notification.clearAll()
        }
    }

    // The screenshot editor: edit opens any image in it, last the newest
    // shot in ~/Pictures/screenshots.
    IpcHandler {
        target: "screenshot"
        function edit(path: string): void {
            Services.Screenshot.edit(path, "", false)
        }
        function last(): void {
            Services.Screenshot.editLast()
        }
    }

    // The screen-share picker, called by scripts/share-picker with the path
    // of the socket it's listening on (see services/ScreenShare.qml).
    IpcHandler {
        target: "sharePicker"
        enabled: Services.Compositor.canPickShares
        function open(path: string): string {
            return Services.ScreenShare.open(path)
        }
    }

    // Recording the screen (scripts/screenrecord): toggle, start, stop;
    // sound true|false for whether the next one has the system's sound;
    // status says what it's doing.
    IpcHandler {
        target: "screenRecord"
        function toggle(): void {
            Services.ScreenRecord.toggle()
        }
        function start(): void {
            Services.ScreenRecord.start()
        }
        function stop(): void {
            Services.ScreenRecord.stop()
        }
        function sound(on: bool): void {
            Services.ScreenRecord.setSound(on)
        }
        function status(): string {
            const r = Services.ScreenRecord
            return r.recording ? "recording " + r.clock + (r.current.recording ? (r.soundNow ? " with system sound" : " without sound") : "")
                : "idle, next " + (r.withSound ? "with" : "without") + " system sound"
        }
    }

    // Night light (services/NightLight): toggle, or a temperature in kelvin (2500-6500).
    IpcHandler {
        target: "nightLight"
        function toggle(): void {
            Services.NightLight.toggle()
        }
        function setTemperature(kelvin: int): void {
            Services.NightLight.setTemperature(kelvin)
        }
    }

    IpcHandler {
        target: "ollamaChat"
        function changeVisible(): void {
            if (!chatLoader.active) {
                chatLoader.active = true
                chatLoader.item.visible = true
            } else {
                chatLoader.item.visible = !chatLoader.item.visible
            }
        }
    }

    IpcHandler {
        target: "visBottom"

        function toggle() {
            visBottom.visible = !visBottom.visible
        }
    }

    // The optional features (services/Features), for scripts, and for turning
    // one off when the screen can't be read:
    //   qs ipc call features status
    //   qs ipc call features set desktopEffects false
    IpcHandler {
        target: "features"

        function status(): string {
            const f = Services.Features;
            const s = {};
            for (const name of f.names)
                s[name] = f[name];
            s.panorama = Services.Panorama.switching;
            s.homeDisplay = Services.HomeOutput.name;
            s.firefox = Services.FirefoxTheme.status;
            return JSON.stringify(s);
        }

        function set(name: string, on: bool): string {
            if (!Services.Features.set(name, on))
                return "Unknown feature: " + name + " (" + Services.Features.names.join(", ") + ")";
            return status();
        }
    }

    // Preferred home display (Omarchy test branch).
    // Test and inspect the service before its Book controls are installed.
    IpcHandler {
        target: "homeOutput"

        function status(): string {
            return JSON.stringify({
                preferred: Services.HomeOutput.preferredName || "auto",
                active: Services.HomeOutput.name,
                fallback: Services.HomeOutput.usingFallback,
                connected: Services.HomeOutput.outputs.map(s => s.name),
                edgeMode: Services.HomeOutput.edgeMode,
                sharedEdges: Services.HomeOutput.sharedEdges,
                edgeThickness: {
                    left: launcherTrigger.implicitWidth,
                    right: githubTrigger.implicitWidth,
                    bottom: notepadTrigger.implicitHeight
                },
                geometry: Services.HomeOutput.outputs.map(s => ({
                    name: s.name, x: s.x, y: s.y, width: s.width, height: s.height
                }))
            })
        }

        function setPreferred(name: string): string {
            const output = name === "auto" ? "" : name;
            if (!Services.HomeOutput.setPreferred(output))
                return "Unknown or disconnected display: " + name;
            return status();
        }

        function setEdgeMode(mode: string): string {
            if (!Services.HomeOutput.setEdgeMode(mode))
                return "Unknown edge mode: " + mode + " (original, comfortable, adaptive)";
            return status();
        }

        function reset(): string {
            Services.HomeOutput.reset();
            return status();
        }
    }

    IpcHandler {
        target: "launcherWindow"

        function toggle() {
            if (root.launcherOpen && !root.activeLauncher.closing)
                root.closeLauncher()
            else
                root.openLauncher("", false)
        }

        // dial | trie | catalogue
        function style(id: string) {
            Services.LauncherStyle.setStyle(id)
        }

        function cycleStyle() {
            Services.LauncherStyle.cycle()
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() {
            if (!wallpaperLoader.active)
                wallpaperLoader.active = true
            const picker = wallpaperLoader.item
            if (!picker.visible || picker.closing)
                picker.open()
            else
                picker.close()
        }
        function set(path: string): void {
            Services.WallpaperEngine.set(path)
        }
        function wallhaven(): void {
            if (!wallpaperLoader.active)
                wallpaperLoader.active = true
            wallpaperLoader.item.open()
            wallpaperLoader.item.setMode("wallhaven")
        }
        // The picker on its Wallpaper Engine tab.
        function engine(): void {
            if (!wallpaperLoader.active)
                wallpaperLoader.active = true
            wallpaperLoader.item.open()
            wallpaperLoader.item.setMode("engine")
        }
        function current(): string {
            return Services.WallpaperEngine.current
        }
    }

    Timer {
        id: closeWindowSwitcherTimer
        interval: 300
        onTriggered: windowSwitcherLoader.active = false
    }

    IpcHandler {
        target: "clipboardManager"
        function changeVisible(): void {
            if (!clipboardLoader.active)
                clipboardLoader.active = true
            const clipboard = clipboardLoader.item
            if (!clipboard.visible) {
                clipboard.open()
            } else {
                clipboard.close()
            }
        }
    }

    Timer {
        id: closeClipboardTimer
        interval: 600
        // unless it was opened again in the meantime
        onTriggered: if (!clipboardLoader.item?.visible) clipboardLoader.active = false
    }

    Connections {
        target: clipboardLoader.item
        function onVisibleChanged() {
            if (clipboardLoader.item && !clipboardLoader.item.visible) {
                closeClipboardTimer.start()
            }
        }
    }

    // Isolated clipboard history (Omarchy test branch).
    IpcHandler {
        target: "clipboardHistory"

        function status(): string {
            return JSON.stringify({
                isolatedRice: Services.ClipboardHistory.inRice,
                enabled: Services.ClipboardHistory.historyEnabled,
                collecting: Services.ClipboardHistory.collecting,
                textWatcher: Services.ClipboardHistory.textRunning,
                imageWatcher: Services.ClipboardHistory.imageRunning
            });
        }

        function setEnabled(on: bool): string {
            if (!Services.ClipboardHistory.setEnabled(on))
                return "Clipboard capture is only managed in the isolated rice.";
            return status();
        }
    }

    IpcHandler {
        target: "notepad"
        function toggle(): void {
            notepadLoader.ensure().toggle()
        }
    }

    IpcHandler {
        target: "powerMenu"
        function toggle(): void {
            if (!powerMenu.visible) {
                powerMenu.open()
            } else {
                powerMenu.close()
            }
        }
    }

    IpcHandler {
        target: "desktopTheme"
        function toggle(): void {
            Services.DesktopTheme.toggle()
        }
        function enable(): void {
            if (!Services.DesktopTheme.enabled)
                Services.DesktopTheme.toggle()
        }
        function set(theme: string): void {
            Services.DesktopTheme.setTheme(theme)
        }
        function disable(): void {
            Services.DesktopTheme.setTheme("")
        }
        function screenEffect(mode: string): void {
            Services.DesktopTheme.setScreenEffect(mode)
        }
    }

    IpcHandler {
        target: "themes"
        function toggle(): void {
            lockThemesLoader.ensure().toggle()
        }
        function desktop(): void {
            lockThemesLoader.ensure().openTab("desktop")
        }
        function lockscreen(): void {
            lockThemesLoader.ensure().openTab("lock")
        }
        function widgets(): void {
            lockThemesLoader.ensure().openTab("widgets")
        }
    }

    IpcHandler {
        target: "widgets"
        function toggle(): void {
            const panel = lockThemesLoader.item
            if (panel && panel.visible && panel.tab === "widgets")
                panel.close()
            else
                lockThemesLoader.ensure().openTab("widgets")
        }
        function enable(id: string): void {
            Services.DesktopWidgets.setEnabled(id, true)
        }
        function disable(id: string): void {
            Services.DesktopWidgets.setEnabled(id, false)
        }
        function reset(): void {
            Services.DesktopWidgets.resetPositions()
        }
    }

    IpcHandler {
        target: "lockscreen"
        function toggle(): void {
            lockThemesLoader.ensure().toggle()
        }
        function open(): void {
            lockThemesLoader.ensure().open()
        }
        function close(): void {
            if (lockThemesLoader.item?.visible)
                lockThemesLoader.item.close()
        }
        function lock(): void {
            lockThemesLoader.ensure().lockNow()
            lockThemesLoader.release()
        }
        function preview(theme: string): void {
            lockThemesLoader.ensure().preview(theme)
            lockThemesLoader.release()
        }
    }

    IpcHandler {
        target: "keybinds"
        function toggle(): void {
            if (!Services.Compositor.canEditBinds) {
                root.openKeybinds()
                return
            }
            if (!keybindsLoader.active)
                keybindsLoader.active = true
            keybindsLoader.item.toggle()
        }
        function open(): void {
            root.openKeybinds()
        }
        function close(): void {
            if (keybindsLoader.item?.visible)
                keybindsLoader.item.close()
        }
    }

    Timer {
        id: closeKeybindsTimer
        interval: 600
        // unless it was opened again in the meantime
        onTriggered: if (!keybindsLoader.item?.visible) keybindsLoader.active = false
    }

    Connections {
        target: keybindsLoader.item
        function onVisibleChanged() {
            if (keybindsLoader.item && !keybindsLoader.item.visible)
                closeKeybindsTimer.start()
        }
    }

    // The customizer's book (SUPER+I): toggle it (where it was left), open
    // it at a chapter or spread ("opening", "bar", "disc", "gaps", "theme",
    // "palette", "desktop", "notices", "pet", "edgeline", "edgeTabs", or a
    // chapter's number; "" for where it was left), or close it.
    IpcHandler {
        target: "customizer"
        function toggle(): void {
            root.toggleCustomizer("")
        }
        function open(where: string): void {
            root.openCustomizer(where)
        }
        function close(): void {
            if (customizerLoader.item?.visible)
                customizerLoader.item.close()
        }
    }

    Timer {
        id: closeCustomizerTimer
        interval: 600
        // unless it was opened again in the meantime
        onTriggered: if (!customizerLoader.item?.visible) customizerLoader.active = false
    }

    Connections {
        target: customizerLoader.item
        function onVisibleChanged() {
            if (customizerLoader.item && !customizerLoader.item.visible)
                closeCustomizerTimer.start()
        }
    }

    // Hyprland's window settings, as the book's Windows chapter sets them:
    // set an option ("general.gaps_in", "decoration.rounding",
    // "decoration.blur.enabled"…) to a value, or give one (or all) back to
    // the theme's or the config's.
    IpcHandler {
        target: "windowLook"
        enabled: Services.Compositor.canSetOptions
        function set(key: string, value: string): void {
            Services.WindowLook.setText(key, value)
        }
        function reset(key: string): void {
            Services.WindowLook.clear(key)
        }
        function resetAll(): void {
            Services.WindowLook.clearAll()
        }
        function get(key: string): string {
            return String(Services.WindowLook.value(key))
        }
    }

    // The bar's chapter of the book (SUPER+B), and its settings for scripts:
    // setStyle pills, strip, floating or frame (toggleStyle: the next one
    // round; style: which); setInset how far, in px, the floating pill's
    // ends stand in from the screen's sides; setFrame how thick, in px, the
    // frame round the screen is;
    // toggleWidget takes one of cpu, memory, temp, battery, clock, network,
    // bluetooth, volume, updates, settings, media, tray, pet; setColor a
    // "#rrggbb" ("" for the wallpaper's); setTransparency 0 (solid) to 100;
    // setWidth a widget (not the tray or pet) and px (0 for auto);
    // setOverflow hover, always or cut.
    IpcHandler {
        target: "barSettings"
        function toggle(): void {
            root.toggleCustomizer("bar")
        }
        function open(): void {
            root.openCustomizer("bar")
        }
        function close(): void {
            if (customizerLoader.item?.visible)
                customizerLoader.item.close()
        }
        function setStyle(style: string): void {
            Services.BarSettings.setStyle(style)
        }
        function toggleStyle(): void {
            Services.BarSettings.toggleStyle()
        }
        function style(): string {
            return Services.BarSettings.style
        }
        function setInset(px: int): void {
            Services.BarSettings.setInset(px)
        }
        function setFrame(px: int): void {
            Services.BarSettings.setFrameWidth(px)
        }
        function toggleWidget(id: string): void {
            Services.BarSettings.toggle(id)
        }
        function setColor(color: string): void {
            Services.BarSettings.setCustomColor(color)
        }
        function setTransparency(percent: int): void {
            Services.BarSettings.setTransparency(percent / 100)
        }
        function resetLook(): void {
            Services.BarSettings.resetLook()
        }
        function setWidth(id: string, px: int): void {
            Services.BarSettings.setWidth(id, px)
        }
        function setOverflow(mode: string): void {
            Services.BarSettings.setOverflow(mode)
        }
        function resetWidths(): void {
            Services.BarSettings.resetWidths()
        }
    }

    IpcHandler {
        target: "avatarPicker"
        function toggle(): void {
            const picker = avatarLoader.ensure()
            if (!picker.opened) {
                picker.open()
            } else {
                picker.close()
            }
        }
    }

    // The edge line: open or fold it (toggle/open/close), open it on a tab
    // (its number, from 1) or on the tab with a panel (workspaces, calendar,
    // media, wifi, bluetooth, sound, system, notes, notifications, tray),
    // minimal mode (only the line), move it (an edge and how far along it,
    // 0 to 1), or hide it altogether. Its tabs are set in the customizer
    // (chapter IX).
    IpcHandler {
        target: "edgeLine"
        function toggle(): void {
            Services.EdgeLine.toggle()
        }
        function open(): void {
            Services.EdgeLine.setOpen(true)
        }
        function close(): void {
            Services.EdgeLine.setOpen(false)
        }
        function tab(n: int): void {
            Services.EdgeLine.setActiveTab(n - 1)
            Services.EdgeLine.setOpen(true)
        }
        function panel(id: string): void {
            Services.EdgeLine.showPanel(id)
        }
        function minimal(): void {
            Services.EdgeLine.toggleMinimal()
        }
        function setMinimal(on: bool): void {
            Services.EdgeLine.setMinimal(on)
        }
        function place(edge: string, pos: real): void {
            Services.EdgeLine.place(edge, pos)
        }
        function enable(): void {
            Services.EdgeLine.setEnabled(true)
        }
        function disable(): void {
            Services.EdgeLine.setEnabled(false)
        }
        function reset(): void {
            Services.EdgeLine.reset()
        }
    }

    IpcHandler {
        target: "barLayout"
        function reset(): void {
            Services.BarLayout.reset()
        }
        // "top", "bottom", "left" or "right" (or drag the bar there).
        function setEdge(edge: string): void {
            Services.BarLayout.setEdge(edge)
        }
        // To the opposite edge.
        function toggleEdge(): void {
            Services.BarLayout.setEdge(Services.BarLayout.opposite(Services.BarLayout.edge))
        }
        function edge(): string {
            return Services.BarLayout.edge
        }
    }

    IpcHandler {
        target: "calendarWindow"
        function toggle(): void {
            Services.CalendarState.open = !Services.CalendarState.open
        }
    }

    IpcHandler {
        target: "updatesPanel"
        function toggle(): void {
            root.setUpdatesOpen(!(updatesLoader.item !== null && updatesLoader.item.opened))
        }
        function refresh(): void {
            Services.Updates.refresh()
        }
    }

    IpcHandler {
        target: "cavaWidget"
        function toggle(): void {
            cavaWidget.toggle()
        }
        function edit(): void {
            cavaWidget.edit()
        }
        function reset(): void {
            Services.CavaWidget.reset()
        }
    }

    IpcHandler {
        target: "aikiraChat"
        function changeVisible(): void {
            if (!aikiraLoader.active) {
                aikiraLoader.active = true
                aikiraLoader.item.visible = true
            } else {
                aikiraLoader.item.visible = !aikiraLoader.item.visible
            }
        }
    }

    Timer {
        id: closeAikiraTimer
        interval: 600
        onTriggered: aikiraLoader.active = false
    }

    Connections {
        target: aikiraLoader.item
        function onVisibleChanged() {
            if (aikiraLoader.item && !aikiraLoader.item.visible) {
                closeAikiraTimer.start()
            }
        }
    }

    IpcHandler {
        target: "pet"
        function toggle(): void {
            Services.Pet.toggleHub()
        }
        function open(): void {
            if (!Services.Pet.hubOpen)
                Services.Pet.toggleHub()
        }
        function close(): void {
            Services.Pet.hubOpen = false
        }
        function say(text: string): void {
            Services.Pet.say(text)
        }
        function pat(): void {
            Services.Pet.pat()
        }
        function feed(): void {
            Services.Pet.feed()
        }
        function play(): void {
            Services.Pet.play()
        }
        function nap(): void {
            Services.Pet.nap()
        }
        function wake(): void {
            Services.Pet.act("wake")
        }
        function show(): void {
            Services.Pet.setShown(true)
        }
        function hide(): void {
            Services.Pet.setShown(false)
        }
    }
}
