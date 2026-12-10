import QtQuick
import QtQuick.Shapes

// Grimoire's eye: an almond drawn in a line, with a slit pupil standing in
// it. It never takes input.
Shape {
    id: eye

    property color stroke: "white"
    property color pupil: stroke
    property real lineWidth: 1
    // How open it is (0 shut, 1 wide).
    property real open: 1

    implicitWidth: 13
    implicitHeight: 7
    preferredRendererType: Shape.CurveRenderer

    readonly property real _h: eye.height * Math.max(0.05, eye.open)
    readonly property real _top: (eye.height - eye._h) / 2

    ShapePath {
        fillColor: "transparent"
        strokeColor: eye.stroke
        strokeWidth: eye.lineWidth
        joinStyle: ShapePath.MiterJoin

        startX: 0
        startY: eye.height / 2
        PathQuad {
            x: eye.width
            y: eye.height / 2
            controlX: eye.width / 2
            controlY: eye._top - eye._h / 2
        }
        PathQuad {
            x: 0
            y: eye.height / 2
            controlX: eye.width / 2
            controlY: eye._top + eye._h * 1.5
        }
    }

    // The slit.
    ShapePath {
        fillColor: eye.pupil
        strokeColor: "transparent"
        strokeWidth: 0

        PathAngleArc {
            centerX: eye.width / 2
            centerY: eye.height / 2
            radiusX: Math.max(0.6, eye.height * 0.16)
            radiusY: eye._h * 0.42
            startAngle: 0
            sweepAngle: 360
        }
    }
}
