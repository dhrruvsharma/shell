pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

// Takes a widget being dragged over to another monitor.
//
// Hyprland takes the pointer from the surface that was pressed at its
// monitor's edge, button still down, and Qt makes that a release. So a
// release on the way over an edge puts a clear sheet over the other monitors
// for a moment: the pointer coming onto one carries the drag on from there
// (and back again, the monitor it came from has one by then). The button
// coming up isn't told to a sheet, so the widget is put down once the pointer
// rests, or at a click. (The sheets can't be up from the start: putting one
// up while a surface is pressed ends the press.)
//
// A compositor that lets a pressed surface keep the pointer beyond the edge
// says where it came up, and the widget goes there.
//
// The owner calls start() with the monitor it's on, track() with where the
// pointer is on it and release(); it puts the widget where carried() says,
// and down on dropped().
Scope {
    id: carry

    property ShellScreen home: null
    // the pointer left on its way to another monitor: the sheets are up
    property bool away: false
    // the drag has gone over to a sheet
    property bool over: false

    property real lastX: 0
    property real lastY: 0
    property real stepX: 0
    property real stepY: 0

    signal carried(var screen, real x, real y)
    signal dropped

    function start(screen, x, y) {
        stop();
        home = screen;
        lastX = x;
        lastY = y;
        stepX = 0;
        stepY = 0;
    }

    function track(x, y) {
        stepX = x - lastX;
        stepY = y - lastY;
        lastX = x;
        lastY = y;
    }

    // The monitor other than `home` that a point on `home` is on, if any.
    function beyond(x, y) {
        const gx = home.x + x;
        const gy = home.y + y;
        return Quickshell.screens.find(s => s !== home && gx >= s.x && gx < s.x + s.width && gy >= s.y && gy < s.y + s.height) ?? null;
    }

    function release() {
        if (over)
            return;
        const there = home ? beyond(lastX, lastY) : null;
        if (there) {
            carried(there, home.x + lastX - there.x, home.y + lastY - there.y);
            finish();
        } else if (home && beyond(lastX + stepX * 2 + Math.sign(stepX) * 3, lastY + stepY * 2 + Math.sign(stepY) * 3)) {
            away = true;
            settle.interval = 400;
            settle.restart();
        } else {
            finish();
        }
    }

    function stop() {
        settle.stop();
        away = false;
        over = false;
    }

    function finish() {
        stop();
        dropped();
    }

    // The pointer never came onto a sheet, or rests on one.
    Timer {
        id: settle
        onTriggered: carry.finish()
    }

    Variants {
        model: carry.away ? Quickshell.screens.filter(s => carry.over || s !== carry.home) : []

        PanelWindow {
            id: sheet

            required property var modelData

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:widget-carry"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors {
                left: true
                right: true
                top: true
                bottom: true
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.ClosedHandCursor
                onPositionChanged: mouse => {
                    carry.over = true;
                    settle.interval = 600;
                    settle.restart();
                    carry.carried(sheet.modelData, mouse.x, mouse.y);
                }
                onPressed: carry.finish()
            }
        }
    }
}
