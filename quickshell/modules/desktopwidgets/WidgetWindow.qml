pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services as Services

// One desktop widget in its own small surface on the Bottom layer (above the
// wallpaper, below windows). Small on purpose: a repaint of a Bottom-layer
// surface makes Hyprland recomposite what is above it, so a clock ticking or
// a progress bar moving only costs its own rectangle.
//
// Drag it anywhere on the widget that isn't a button. While held, the surface
// grows to the whole screen, so the widget moves inside it with plain Qt
// dragging instead of waiting on the compositor for every step; on release
// it shrinks back to the widget at its new place. Dragged over a monitor's
// edge onto another, it goes along (DragCarry) and stays there.
//
// The new anchors and margins reach the compositor with the next frame, and
// that frame's buffer still has the old size, so `body` has to be placed for
// the new surface already: on release it goes back to 0,0 in that same frame
// (going by `full` there drew it at twice its offset for a frame or two,
// as if flying in from elsewhere). On press the small buffer briefly sits
// at the screen's corner, so the widget is hidden until the surface covers
// the screen.
//
// A widget with nothing to show for now (the lyrics, between songs) says so
// with `idle`: its surface then takes no input, or thin air could be grabbed.
// One that minds where on the screen it stands has a `place`, and is told.
PanelWindow {
    id: win

    required property string widgetId
    property Component widget

    property bool held: false
    property bool moved: false
    property real dragX: 0
    property real dragY: 0
    // where on the widget it's held
    property real grabX: 0
    property real grabY: 0
    // the monitor it's been dragged onto, till it's put down
    property ShellScreen carriedTo: null

    readonly property var frac: Services.DesktopWidgets.pos(widgetId)
    readonly property ShellScreen monitor: carriedTo ?? Services.DesktopWidgets.screenOf(frac.screen)
    readonly property real sw: monitor ? monitor.width : 1920
    readonly property real sh: monitor ? monitor.height : 1080
    readonly property real bw: Math.max(1, Math.ceil(loader.implicitWidth))
    readonly property real bh: Math.max(1, Math.ceil(loader.implicitHeight))
    // Kept clear of the bar, on whichever edge it is.
    readonly property real minX: Services.BarLayout.reserveLeft
    readonly property real maxX: sw - Services.BarLayout.reserveRight - bw
    readonly property real minY: Services.BarLayout.reserveTop
    readonly property real maxY: sh - Services.BarLayout.reserveBottom - bh
    readonly property real restX: Math.round(Math.max(minX, Math.min(maxX, frac.x * Math.max(0, sw - bw))))
    readonly property real restY: Math.round(Math.max(minY, Math.min(maxY, frac.y * Math.max(0, sh - bh))))
    readonly property bool full: width >= sw - 1 && height >= sh - 1
    readonly property bool idle: loader.item !== null && loader.item.idle === true
    // Where the widget's middle is across the screen (0 left, 1 right), dragged or at rest
    readonly property real place: ((held && full ? dragX : restX) + bw / 2) / sw

    screen: monitor
    // Mapped once the widget is built at its own size (the loader only runs
    // while the widget is on, so a switched-off one costs nothing).
    visible: loader.item !== null && !closedOnUs
    // Its monitor going away closes the surface for good; it's put up again,
    // on the first monitor till its own is back.
    property bool closedOnUs: false
    onClosed: {
        closedOnUs = true;
        reopen.restart();
    }

    Timer {
        id: reopen
        interval: 300
        onTriggered: win.closedOnUs = false
    }

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell:widget"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors.left: true
    anchors.top: true
    anchors.right: held
    anchors.bottom: held
    margins.left: held ? 0 : restX
    margins.top: held ? 0 : restY
    implicitWidth: bw
    implicitHeight: bh

    readonly property bool standAside: Services.DesktopWidgets.dragged !== "" && Services.DesktopWidgets.dragged !== widgetId
    mask: Region { item: (win.idle && !win.held) || win.standAside ? null : body }

    Item {
        id: body

        x: win.held && win.full ? win.dragX : 0
        y: win.held && win.full ? win.dragY : 0
        width: win.bw
        height: win.bh
        opacity: win.held && !win.full ? 0 : 1

        MouseArea {
            id: grab

            anchors.fill: parent
            cursorShape: win.held && win.moved ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onPressed: mouse => {
                win.dragX = win.restX;
                win.dragY = win.restY;
                win.moved = false;
                win.grabX = mouse.x;
                win.grabY = mouse.y;
                carry.start(win.monitor, win.dragX + mouse.x, win.dragY + mouse.y);
                win.held = true;
                Services.DesktopWidgets.dragged = win.widgetId;
            }
            onPositionChanged: mouse => {
                if (!win.full || carry.over)
                    return;
                if (!win.moved && Math.hypot(mouse.x - win.grabX, mouse.y - win.grabY) < 4)
                    return;
                const x = win.dragX + mouse.x;
                const y = win.dragY + mouse.y;
                carry.track(x, y);
                win.dragTo(x, y);
            }
            onReleased: carry.release()
            onCanceled: carry.release()
        }

        Loader {
            id: loader
            active: Services.DesktopWidgets.enabled(win.widgetId)
            sourceComponent: win.widget
            onLoaded: {
                if ("place" in item)
                    item["place"] = Qt.binding(() => win.place);
            }
        }
    }

    DragCarry {
        id: carry
        onCarried: (screen, x, y) => {
            win.carriedTo = screen;
            win.dragTo(x, y);
        }
        onDropped: win.drop()
    }

    // The pointer's at x, y on the monitor.
    function dragTo(x, y) {
        moved = true;
        dragX = Math.max(minX, Math.min(maxX, x - grabX));
        dragY = Math.max(minY, Math.min(maxY, y - grabY));
    }

    function drop() {
        if (moved)
            Services.DesktopWidgets.setPos(widgetId, dragX / Math.max(1, sw - bw), dragY / Math.max(1, sh - bh), monitor?.name);
        held = false;
        moved = false;
        Services.DesktopWidgets.dragged = "";
        carriedTo = null;
    }
}
