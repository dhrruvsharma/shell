import QtQuick
import QtQuick.Shapes

// A black candle (Grimoire): black wax shaded round like a cylinder, its
// top melted into a pool, wax run down its sides, its wick, and a flame of
// witchfire with its light round it. `burn` is how much of it is left
// (0..1): the body shrinks from the top and the flame rides down with it.
// `gutter` (0..1) drops the flame low and dim, as it is about to go out;
// `lit` false puts it out, a thread of smoke rising from the wick. Still
// unless `alive`: then the flame sways.
Item {
    id: candle

    property real burn: 1
    property bool lit: true
    property real gutter: 0
    property bool alive: false
    property int seed: 1
    property color wax: Hex.wax
    property color fire: Hex.witchfire
    property color fireHi: Hex.flameHi
    // The body's width; the flame takes up to `flameRoom` above it.
    property real bodyWidth: 22

    readonly property real flameRoom: bodyWidth * 2.4
    readonly property real minBody: bodyWidth * 0.55
    readonly property real bodyHeight: minBody + Math.max(0, height - flameRoom - minBody) * Math.max(0, Math.min(1, burn))
    readonly property real x0: (width - bodyWidth) / 2
    readonly property real cx: width / 2
    // The rim: the top of the body, seen a little from above.
    readonly property real rim: bodyWidth * 0.16
    readonly property real crown: height - bodyHeight
    readonly property color sheen: Qt.tint(wax, Hex.alpha(Hex.boneLight, 0.2))

    // The flame's sway while alive.
    property real phase: 0
    readonly property real sway: alive ? Math.sin(phase * 2.1) * 0.9 + Math.sin(phase * 5.3) * 0.4 : 0
    readonly property real stretch: alive ? 1 + Math.sin(phase * 3.7) * 0.05 + Math.sin(phase * 9.1) * 0.03 : 1

    implicitWidth: bodyWidth * 3
    implicitHeight: 200

    NumberAnimation on phase {
        running: candle.alive && candle.visible
        from: 0
        to: 2 * Math.PI * 10
        duration: 31000
        loops: Animation.Infinite
    }

    function rnd(k) {
        const v = Math.sin(k * 12.9898 + candle.seed * 78.233) * 43758.5453;
        return v - Math.floor(v);
    }

    // The light round the flame, on everything behind it.
    Shape {
        anchors.fill: parent
        visible: candle.lit
        opacity: 1 - candle.gutter * 0.6
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: candle.cx + candle.sway
                centerY: candle.crown - candle.bodyWidth * 0.6
                centerRadius: candle.bodyWidth * 2.3
                focalX: candle.cx + candle.sway
                focalY: candle.crown - candle.bodyWidth * 0.6
                GradientStop { position: 0; color: Hex.alpha(candle.fire, 0.34) }
                GradientStop { position: 0.35; color: Hex.alpha(candle.fire, 0.12) }
                GradientStop { position: 1; color: Hex.alpha(candle.fire, 0) }
            }

            PathAngleArc {
                centerX: candle.cx + candle.sway
                centerY: candle.crown - candle.bodyWidth * 0.6
                radiusX: candle.bodyWidth * 2.3
                radiusY: candle.bodyWidth * 2.3
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    // The body, rounded by its shading.
    Rectangle {
        x: candle.x0
        y: candle.crown + candle.rim
        width: candle.bodyWidth
        height: candle.bodyHeight - candle.rim
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.darker(candle.wax, 1.3) }
            GradientStop { position: 0.24; color: candle.sheen }
            GradientStop { position: 0.5; color: candle.wax }
            GradientStop { position: 0.85; color: Qt.darker(candle.wax, 1.6) }
            GradientStop { position: 1; color: Qt.lighter(candle.wax, 1.25) }
        }
    }

    // Wax run down its sides from the rim.
    Repeater {
        model: 4

        Rectangle {
            required property int index
            readonly property real len: candle.bodyWidth * (0.3 + 1.6 * candle.rnd(index + 1)) * Math.min(1, (candle.bodyHeight - candle.rim) / (candle.bodyWidth * 2))
            x: candle.x0 + (index % 2 === 0 ? -1.2 : candle.bodyWidth - width + 1.2) + (index < 2 ? 0 : (index % 2 === 0 ? 1 : -1) * candle.bodyWidth * 0.28)
            y: candle.crown + candle.rim * 0.6
            width: candle.bodyWidth * (0.15 + 0.08 * candle.rnd(index + 9))
            height: len
            radius: width / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: candle.sheen }
                GradientStop { position: 0.6; color: candle.wax }
                GradientStop { position: 1; color: Qt.darker(candle.wax, 1.4) }
            }
        }
    }

    // The top: a pool of melted wax inside the rim, lit by the flame.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Hex.alpha(Hex.boneLight, 0.28)
            strokeWidth: 0.8
            fillGradient: LinearGradient {
                x1: candle.cx
                y1: candle.crown
                x2: candle.cx
                y2: candle.crown + 2 * candle.rim
                GradientStop { position: 0; color: Qt.darker(candle.wax, 1.5) }
                GradientStop { position: 1; color: candle.lit ? Qt.tint(candle.wax, Hex.alpha(candle.fire, 0.35)) : candle.wax }
            }

            PathAngleArc {
                centerX: candle.cx
                centerY: candle.crown + candle.rim
                radiusX: candle.bodyWidth / 2
                radiusY: candle.rim
                startAngle: 0
                sweepAngle: 360
            }
        }

        // The wick, bent over a little.
        ShapePath {
            strokeColor: "#1b1513"
            strokeWidth: Math.max(1, candle.bodyWidth * 0.07)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            startX: candle.cx
            startY: candle.crown + candle.rim
            PathQuad {
                x: candle.cx + candle.bodyWidth * 0.08 + candle.sway * 0.3
                y: candle.crown + candle.rim - candle.bodyWidth * 0.32
                controlX: candle.cx - candle.bodyWidth * 0.02
                controlY: candle.crown + candle.rim - candle.bodyWidth * 0.2
            }
        }
    }

    // The flame: a drop of witchfire, white at its heart.
    Shape {
        id: flame

        anchors.fill: parent
        visible: candle.lit
        preferredRendererType: Shape.CurveRenderer

        readonly property real fx: candle.cx + candle.bodyWidth * 0.06
        readonly property real fy: candle.crown + candle.rim - candle.bodyWidth * 0.22
        readonly property real fh: candle.bodyWidth * 1.55 * (1 - 0.5 * candle.gutter) * candle.stretch
        readonly property real rr: candle.bodyWidth * 0.27 * (1 - 0.25 * candle.gutter)
        readonly property real tipX: flame.fx + candle.sway * 1.6

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: flame.fx
                centerY: flame.fy - flame.rr * 1.1
                centerRadius: flame.fh * 0.78
                focalX: flame.fx
                focalY: flame.fy - flame.rr * 0.9
                GradientStop { position: 0; color: candle.fireHi }
                GradientStop { position: 0.32; color: Qt.lighter(candle.fire, 1.15) }
                GradientStop { position: 0.7; color: candle.fire }
                GradientStop { position: 1; color: Hex.alpha(candle.fire, 0.5) }
            }

            startX: flame.tipX
            startY: flame.fy - flame.fh
            PathCubic {
                x: flame.fx + flame.rr
                y: flame.fy - flame.rr
                control1X: flame.tipX + flame.rr * 0.25
                control1Y: flame.fy - flame.fh * 0.62
                control2X: flame.fx + flame.rr
                control2Y: flame.fy - flame.rr - flame.fh * 0.22
            }
            PathArc {
                x: flame.fx - flame.rr
                y: flame.fy - flame.rr
                radiusX: flame.rr
                radiusY: flame.rr
                useLargeArc: false
                direction: PathArc.Clockwise
            }
            PathCubic {
                x: flame.tipX
                y: flame.fy - flame.fh
                control1X: flame.fx - flame.rr
                control1Y: flame.fy - flame.rr - flame.fh * 0.22
                control2X: flame.tipX - flame.rr * 0.25
                control2Y: flame.fy - flame.fh * 0.62
            }
        }
    }

    // Put out: a thread of smoke from the wick.
    Shape {
        anchors.fill: parent
        visible: !candle.lit
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Hex.alpha(Hex.ash, 0.45)
            strokeWidth: 1
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            startX: candle.cx + candle.bodyWidth * 0.08
            startY: candle.crown + candle.rim - candle.bodyWidth * 0.32
            PathCubic {
                x: candle.cx - candle.bodyWidth * 0.1
                y: candle.crown - candle.bodyWidth * 2
                control1X: candle.cx + candle.bodyWidth * 0.5
                control1Y: candle.crown - candle.bodyWidth * 0.7
                control2X: candle.cx - candle.bodyWidth * 0.5
                control2Y: candle.crown - candle.bodyWidth * 1.3
            }
        }
    }
}
