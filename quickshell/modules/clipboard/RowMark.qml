import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.modules.customizer

// The entry chosen, marked on the paper in the theme's way (BookStyle's
// `mark`): a loop of the pen round it, corner brackets, a line under it, or
// a stroke of the brush behind it. It glides to the next one; a stroke of
// the brush is made afresh instead.
Item {
    id: mark

    // What it's round, in the list's coordinates.
    property Item target: null
    readonly property string kind: BookStyle.b.mark ?? "ring"
    readonly property bool shown: mark.target !== null

    // Follows the target at once until it's been somewhere, and glides after.
    property bool settled: false
    onTargetChanged: {
        if (mark.target === null) {
            mark.settled = false;
            return;
        }
        Qt.callLater(() => mark.settled = mark.target !== null);
        if (mark.kind === "brush")
            strokeAgain.restart();
    }

    x: mark.target ? mark.target.x : 0
    y: mark.target ? mark.target.y : 0
    width: mark.target ? mark.target.width : 0
    height: mark.target ? mark.target.height : 0
    visible: mark.shown

    Behavior on x {
        enabled: mark.settled && mark.kind !== "brush"
        NumberAnimation {
            duration: 190
            easing.type: Easing.OutCubic
        }
    }
    Behavior on y {
        enabled: mark.settled && mark.kind !== "brush"
        NumberAnimation {
            duration: 190
            easing.type: Easing.OutCubic
        }
    }
    Behavior on height {
        enabled: mark.settled && mark.kind !== "brush"
        NumberAnimation {
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    property real reveal: 1
    NumberAnimation {
        id: strokeAgain
        target: mark
        property: "reveal"
        from: 0
        to: 1
        duration: 260
        easing.type: Easing.OutCubic
    }

    // The wash under whichever mark it is.
    Rectangle {
        visible: mark.kind !== "brush"
        anchors.fill: parent
        anchors.margins: 1
        radius: mark.kind === "ring" ? 9 : Math.min(BookStyle.b.radius ?? 0, 8)
        color: Colors.withAlpha(BookStyle.accent, BookStyle.lightPaper ? 0.09 : 0.12)
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({ ring: ring, box: box, underline: line, brush: brush })[mark.kind] ?? ring
    }

    // Drawn round it with a pen: not quite square, and past its own start.
    Component {
        id: ring

        Shape {
            id: loop
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: BookStyle.accent
                strokeWidth: 1.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathPolyline {
                    path: {
                        const pts = [];
                        const w = loop.width / 2, h = loop.height / 2;
                        const nx = Math.max(4, w / 9), ny = Math.max(2.6, h / 9);
                        const n = 96;
                        const pow = (v, e) => Math.sign(v) * Math.pow(Math.abs(v), 2 / e);
                        for (let i = 0; i <= n; i++) {
                            const a = -2.2 + i / n * (Math.PI * 2 + 0.34);
                            const slip = i / n * 1.8 - 0.6;
                            pts.push(Qt.point(w + pow(Math.cos(a), nx) * (w - 1.5 + slip + 0.7 * Math.sin(3 * a + 1)),
                                h + pow(Math.sin(a), ny) * (h - 1.5 + slip + 0.7 * Math.sin(2 * a + 0.4))));
                        }
                        return pts;
                    }
                }
            }
        }
    }

    Component {
        id: box

        Item {
            id: brackets

            Repeater {
                model: 4

                Item {
                    required property int index
                    readonly property bool atRight: index % 2 === 1
                    readonly property bool atFoot: index > 1
                    x: atRight ? brackets.width - width : 0
                    y: atFoot ? brackets.height - height : 0
                    width: 11
                    height: 11

                    Rectangle {
                        y: parent.atFoot ? parent.height - 2 : 0
                        width: parent.width
                        height: 2
                        color: BookStyle.accent
                    }
                    Rectangle {
                        x: parent.atRight ? parent.width - 2 : 0
                        width: 2
                        height: parent.height
                        color: BookStyle.accent
                    }
                }
            }
        }
    }

    Component {
        id: line

        Item {
            Rectangle {
                anchors.bottom: parent.bottom
                x: 6
                width: parent.width - 12
                height: 2
                color: BookStyle.accent
            }
        }
    }

    Component {
        id: brush

        Item {
            BrushStroke {
                anchors.fill: parent
                anchors.margins: -3
                ink: Colors.withAlpha(BookStyle.themeId === "sekiro" ? BookStyle.accent : BookStyle.ink, BookStyle.themeId === "sekiro" ? 0.5 : 0.15)
                reveal: mark.reveal
                seed: 5
                dry: 0.45
                weight: 0.94
            }
        }
    }
}
