pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services as Services

// The clipboard, opened where the pointer is (SUPER+V, or
// `qs ipc call clipboardManager changeVisible`): a scroll hung from it
// (ClipboardScroll), which rolls up again with Escape, a click anywhere else,
// or an entry chosen.
//
// Nothing says where the pointer is until it's over one of the shell's own
// surfaces, so each screen gets a clear one, and the compositor tells
// whichever the pointer's on where it is there, without its being moved. The
// others are there to be clicked too. All of it is made for each opening and
// let go after.
Scope {
    id: root

    // Up, until it starts to roll away; the keyboard and the pointer are the
    // windows' again from then.
    property bool open: false
    // There at all.
    readonly property bool shown: surfaces.active
    // The section it was last left at.
    property int section: 0

    // The surface it's hung on, and where the pointer was there.
    property var host: null
    property point at: Qt.point(0, 0)
    property bool dragging: false

    function show() {
        // Rolling away still: that one's dropped for a new one here.
        if (root.shown && !root.open)
            surfaces.active = false;
        if (root.shown)
            return;
        root.host = null;
        root.dragging = false;
        root.open = true;
        surfaces.active = true;
    }

    function close() {
        if (root.host)
            root.closeAsked();
        else
            root.drop();
    }
    signal closeAsked

    function toggle() {
        if (root.open)
            root.close();
        else
            root.show();
    }

    function drop() {
        root.open = false;
        root.host = null;
        surfaces.active = false;
    }

    function found(surface, x, y) {
        if (root.host || !root.open)
            return;
        root.at = Qt.point(x, y);
        root.host = surface;
    }

    LazyLoader {
        id: surfaces
        active: false

        Scope {
            ClipHistory {
                id: kept
                Component.onCompleted: load()
            }

            Variants {
                model: Quickshell.screens

                PanelWindow {
                    id: surface

                    required property var modelData
                    readonly property bool hosts: root.host === surface
                    readonly property bool focused: surface.modelData === Services.Compositor.focusedScreen

                    screen: surface.modelData
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.namespace: "quickshell:clipboard"
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.keyboardFocus: root.open && (root.host ? surface.hosts : surface.focused) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
                    anchors {
                        top: true
                        bottom: true
                        left: true
                        right: true
                    }
                    // Nothing's in the way of the pointer once it's going, or
                    // while an entry's dragged out.
                    mask: Region {
                        item: root.open && !root.dragging ? everywhere : null
                    }

                    Item {
                        id: everywhere
                        anchors.fill: parent

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.AllButtons
                            onEntered: root.found(surface, mouseX, mouseY)
                            onPositionChanged: mouse => root.found(surface, mouse.x, mouse.y)
                            onPressed: mouse => {
                                if (root.host)
                                    root.close();
                                else
                                    root.found(surface, mouse.x, mouse.y);
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            // Made ready on the screen in use while the
                            // pointer's place is found out.
                            active: surface.hosts || !root.host && surface.focused
                            focus: true
                            sourceComponent: hung
                        }
                    }

                    // No pointer (a touchscreen, say): the middle of the
                    // screen in use.
                    Timer {
                        running: surface.focused && !root.host && surface.backingWindowVisible
                        interval: 180
                        onTriggered: root.found(surface, surface.width / 2, surface.height * 0.22)
                    }

                    Component {
                        id: hung

                        ClipboardScroll {
                            id: scroll
                            history: kept
                            section: root.section
                            onSectionChanged: root.section = scroll.section
                            onDraggingChanged: root.dragging = scroll.dragging
                            onClosing: root.open = false
                            onGone: root.drop()

                            // Hung once it's known where, and there's
                            // something to write on it.
                            readonly property bool ready: surface.hosts && kept.ready && scroll.drawn > 0
                            onReadyChanged: if (scroll.ready && scroll.phase === "warming")
                                Qt.callLater(() => scroll.hang(root.at.x, root.at.y))

                            Connections {
                                target: root
                                function onCloseAsked() {
                                    scroll.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
