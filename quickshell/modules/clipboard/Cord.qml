import QtQuick
import QtQuick.Shapes
import qs.colors

// The cord the scroll hangs by: from a ring on the rod up over the pin and
// down to the other, `fall` px of it, twisted from two strands. A lit one
// glows instead.
Item {
    id: cord

    property real fall: 26
    property real reach: 74     // from the pin out to either ring
    property color tone: ScrollStyle.cord
    readonly property bool lit: ScrollStyle.lit

    width: 2 * cord.reach
    height: cord.fall

    Shape {
        anchors.fill: parent
        visible: cord.lit
        preferredRendererType: Shape.CurveRenderer
        opacity: 0.28

        ShapePath {
            strokeColor: cord.tone
            strokeWidth: 5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: 0
            startY: cord.fall

            PathQuad {
                x: cord.reach
                y: 0
                controlX: cord.reach * 0.55
                controlY: cord.fall * 0.62
            }
            PathQuad {
                x: 2 * cord.reach
                y: cord.fall
                controlX: cord.reach * 1.45
                controlY: cord.fall * 0.62
            }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: cord.lit ? cord.tone : Qt.darker(cord.tone, 1.5)
            strokeWidth: cord.lit ? 1.4 : 2.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: 0
            startY: cord.fall

            PathQuad {
                x: cord.reach
                y: 0
                controlX: cord.reach * 0.55
                controlY: cord.fall * 0.62
            }
            PathQuad {
                x: 2 * cord.reach
                y: cord.fall
                controlX: cord.reach * 1.45
                controlY: cord.fall * 0.62
            }
        }

        ShapePath {
            strokeColor: cord.lit ? "transparent" : Qt.lighter(cord.tone, 1.35)
            strokeWidth: 1.5
            strokeStyle: ShapePath.DashLine
            dashPattern: [1.6, 1.3]
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.RoundJoin
            startX: 0
            startY: cord.fall

            PathQuad {
                x: cord.reach
                y: 0
                controlX: cord.reach * 0.55
                controlY: cord.fall * 0.62
            }
            PathQuad {
                x: 2 * cord.reach
                y: cord.fall
                controlX: cord.reach * 1.45
                controlY: cord.fall * 0.62
            }
        }
    }

    // The pin it hangs from.
    Rectangle {
        x: cord.reach - width / 2
        y: -height / 2
        width: 9
        height: 9
        radius: 4.5
        color: Qt.darker(ScrollStyle.knobTone, 1.9)

        Rectangle {
            x: 1
            y: 1
            width: 7
            height: 7
            radius: 3.5
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.lighter(ScrollStyle.knobTone, 1.35)
                }
                GradientStop {
                    position: 1
                    color: Qt.darker(ScrollStyle.knobTone, 1.35)
                }
            }
        }
    }
}
