pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.services as Services

// A 0..1 meter in the look of a desktop theme (WidgetStyle.bar): a rounded
// line, HUD segments, an ASCII gauge, an orbit with a glowing body, a
// hairline, a tapering brush stroke, a neon tube with a lit tip, a line of
// ink ending in a blot, a gilt bar with a diamond tip, a strip of leaded
// glass lighting pane by pane, a newspaper's ruled bar, hazard tape in a
// steel channel, a brass vernier scale with its pointer, a lit tube with a
// bright head and bubbles rising off it, a string of prayer beads told
// up to the value, a sword drawn from its scabbard as far as the value,
// Sekiro's posture gauge, filling from the middle out, or a vein of
// witchfire with a drop gathering at its head.
//
// Only the theme's own look is built (one Loader): every look at once, most
// of them hidden, cost a few hundred items per bar.
Item {
    id: bar

    property string themeId
    property real value: 0
    // A slider's track: filled from its start even where the theme's meter
    // fills from its middle (Sekiro's posture).
    property bool fromStart: false
    readonly property var st: WidgetStyle.of(themeId)
    // The theme's accent and text colour; a page printed in other inks (the
    // customizer's book on cream stock) sets its own.
    property color accent: WidgetStyle.accent(themeId)
    readonly property real v: Math.max(0, Math.min(1, value))
    property color ink: WidgetStyle.ink(themeId)
    readonly property color track: Colors.withAlpha(ink, 0.14)

    implicitWidth: st.bar === "ascii" ? look.implicitWidth : 200
    implicitHeight: st.bar === "ascii" ? look.implicitHeight
        : ({ orbit: 10, segments: 6, neon: 6, ink: 6, hairline: 3, deco: 9, glass: 9, rule: 8, hazard: 9, vernier: 11, sonar: 12, mala: 10, sword: 12, posture: 12, drip: 12 })[st.bar] ?? 4

    Loader {
        id: look
        anchors.fill: parent
        sourceComponent: ({
            line: lineLook,
            segments: segmentsLook,
            ascii: asciiLook,
            orbit: orbitLook,
            hairline: hairlineLook,
            brush: brushLook,
            neon: neonLook,
            ink: inkLook,
            deco: decoLook,
            glass: glassLook,
            rule: ruleLook,
            hazard: hazardLook,
            vernier: vernierLook,
            sonar: sonarLook,
            mala: malaLook,
            sword: swordLook,
            posture: postureLook,
            drip: dripLook
        })[bar.st.bar] ?? null
    }

    component Cell: Text {
        font.family: bar.st.mono
        font.pixelSize: 13
    }

    // line
    Component {
        id: lineLook

        Item {
            Rectangle {
                width: parent.width
                height: 4
                radius: 2
                color: bar.track

                Rectangle {
                    width: parent.width * bar.v
                    height: parent.height
                    radius: 2
                    color: bar.accent
                }
            }
        }
    }

    // segments
    Component {
        id: segmentsLook

        Item {
            Row {
                spacing: 2

                Repeater {
                    model: 20

                    Rectangle {
                        required property int index
                        width: (bar.width - 19 * 2) / 20
                        height: 6
                        color: (index + 0.5) / 20 <= bar.v ? bar.accent : bar.track
                    }
                }
            }
        }
    }

    // ascii
    Component {
        id: asciiLook

        Item {
            implicitWidth: ascii.implicitWidth
            implicitHeight: ascii.implicitHeight

            Row {
                id: ascii

                readonly property int cells: 22
                readonly property int filled: Math.round(bar.v * cells)

                Cell { text: "["; color: Colors.withAlpha(bar.ink, 0.6) }
                Cell { text: "#".repeat(ascii.filled); color: bar.accent }
                Cell { text: "·".repeat(ascii.cells - ascii.filled); color: Colors.withAlpha(bar.ink, 0.3) }
                Cell { text: "]"; color: Colors.withAlpha(bar.ink, 0.6) }
            }
        }
    }

    // orbit
    Component {
        id: orbitLook

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.ink, 0.22)
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 2
                radius: 1
                color: Colors.withAlpha(bar.accent, 0.85)
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * bar.v - width / 2
                width: 14
                height: 14
                radius: 7
                color: Colors.withAlpha(bar.accent, 0.22)

                Rectangle {
                    anchors.centerIn: parent
                    width: 7
                    height: 7
                    radius: 3.5
                    color: bar.accent
                }
            }
        }
    }

    // hairline
    Component {
        id: hairlineLook

        Item {
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.ink, 0.16)

                Rectangle {
                    width: parent.width * bar.v
                    height: 1
                    color: Colors.withAlpha(bar.ink, 0.8)
                }
            }
        }
    }

    // brush
    Component {
        id: brushLook

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.accent, 0.18)
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 4
                radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Colors.withAlpha(bar.accent, 0.15) }
                    GradientStop { position: 0.7; color: Colors.withAlpha(bar.accent, 0.75) }
                    GradientStop { position: 1; color: bar.accent }
                }
            }
        }
    }

    // neon
    Component {
        id: neonLook

        Item {
            id: neonBar
            anchors.fill: parent

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.accent, 0.25)
            }

            Repeater {
                model: 9

                Rectangle {
                    required property int index
                    x: neonBar.width * (index + 1) / 10
                    y: (neonBar.height - height) / 2
                    width: 1
                    height: 5
                    color: Colors.withAlpha(bar.accent, 0.3)
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 6
                color: Colors.withAlpha(bar.accent, 0.22)
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 2
                color: bar.accent
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, parent.width * bar.v - width)
                width: 3
                height: 8
                color: Services.DesktopTheme.accent2Of(bar.themeId)
            }
        }
    }

    // ink
    Component {
        id: inkLook

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.ink, 0.14)
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 3
                radius: 1.5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Colors.withAlpha(bar.accent, 0.5) }
                    GradientStop { position: 1; color: bar.accent }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * bar.v - width / 2
                visible: bar.v > 0.01
                width: 6
                height: 6
                radius: 3
                color: bar.accent
            }
        }
    }

    // deco
    Component {
        id: decoLook

        Item {
            anchors.fill: parent

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.accent, 0.35)
            }

            Repeater {
                model: 3

                Rectangle {
                    required property int index
                    x: bar.width * (index + 1) / 4
                    y: (bar.height - height) / 2
                    width: 1
                    height: 7
                    color: Colors.withAlpha(bar.accent, 0.45)
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * bar.v
                height: 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.darker(bar.accent, 1.6) }
                    GradientStop { position: 0.7; color: bar.accent }
                    GradientStop { position: 1; color: Qt.lighter(bar.accent, 1.25) }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * bar.v - width / 2
                visible: bar.v > 0.01
                width: 7
                height: 7
                rotation: 45
                color: Qt.lighter(bar.accent, 1.3)
                border.width: 1
                border.color: "#0d0b08"
            }
        }
    }

    // glass
    Component {
        id: glassLook

        Rectangle {
            anchors.fill: parent
            color: "#070606"

            Row {
                x: 1
                y: 1
                spacing: 2

                Repeater {
                    model: 14

                    Rectangle {
                        required property int index
                        readonly property var panes: [bar.accent, "#e0a83e", Services.DesktopTheme.accent2Of(bar.themeId), Qt.hsla((Math.max(0, bar.accent.hslHue) + 0.5) % 1, 0.7, 0.46, 1)]
                        readonly property bool lit: (index + 0.5) / 14 <= bar.v
                        width: (bar.width - 2 - 13 * 2) / 14
                        height: bar.height - 2
                        color: panes[index % 4]
                        opacity: lit ? 0.95 : 0.16
                    }
                }
            }
        }
    }

    // rule
    Component {
        id: ruleLook

        Item {
            anchors.fill: parent

            Rectangle {
                width: parent.width
                height: 6
                color: "transparent"
                border.width: 1
                border.color: bar.ink

                Rectangle {
                    x: 1
                    y: 1
                    width: (parent.width - 2) * bar.v
                    height: parent.height - 2
                    color: bar.accent
                }
            }

            Repeater {
                model: 9

                Rectangle {
                    required property int index
                    x: bar.width * (index + 1) / 10
                    y: 6
                    width: 1
                    height: index === 4 ? 2 : 1
                    color: bar.ink
                }
            }
        }
    }

    // hazard
    Component {
        id: hazardLook

        Rectangle {
            anchors.fill: parent
            color: "#16120e"
            border.width: 1
            border.color: "#6c685f"

            HazardStripes {
                x: 1
                y: 1
                width: (parent.width - 2) * bar.v
                height: parent.height - 2
                stripe: 4
                colorA: bar.accent
                colorB: "#16120e"
            }
        }
    }

    // vernier: a brass scale graduated in twentieths, read by a pointer.
    Component {
        id: vernierLook

        Item {
            anchors.fill: parent

            Rectangle {
                y: 3
                width: parent.width
                height: 1
                color: Colors.withAlpha(bar.accent, 0.45)
            }

            ScaleTicks {
                y: 3
                width: parent.width
                height: 6
                step: parent.width / 20
                major: 5
                minorLength: 3
                majorLength: 6
                color: Colors.withAlpha(bar.accent, 0.55)
            }

            Rectangle {
                y: 2
                width: parent.width * bar.v
                height: 3
                color: bar.accent
            }

            Text {
                x: parent.width * bar.v - width / 2
                y: -height + 6
                visible: bar.v > 0.005
                text: "▼"
                font.pixelSize: 8
                color: Qt.lighter(bar.accent, 1.2)
            }
        }
    }

    // sonar: a lit tube with a bright head, bubbles rising off it.
    Component {
        id: sonarLook

        Item {
            anchors.fill: parent

            Rectangle {
                y: parent.height - 7
                width: parent.width
                height: 6
                radius: 3
                color: Colors.withAlpha("#02090e", 0.55)
                border.width: 1
                border.color: Colors.withAlpha(Services.DesktopTheme.accent2Of(bar.themeId), 0.3)

                Rectangle {
                    x: 1
                    y: 1
                    width: Math.max(height, (parent.width - 2) * bar.v)
                    height: parent.height - 2
                    radius: height / 2
                    visible: bar.v > 0.005
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Colors.withAlpha(bar.accent, 0.35) }
                        GradientStop { position: 1; color: Services.DesktopTheme.accent2Of(bar.themeId) }
                    }
                }
            }

            Rectangle {
                x: parent.width * bar.v - width / 2
                y: parent.height - 4 - height / 2
                visible: bar.v > 0.005
                width: 9
                height: 9
                radius: 4.5
                color: Colors.withAlpha(Services.DesktopTheme.accent2Of(bar.themeId), 0.3)
            }

            Repeater {
                model: [{ dx: -3, dy: -9, s: 3 }, { dx: 2, dy: -13, s: 2 }]

                Rectangle {
                    required property var modelData
                    x: bar.width * bar.v + modelData.dx - width / 2
                    y: bar.height + modelData.dy - height / 2
                    visible: bar.v > 0.05
                    width: modelData.s
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.withAlpha(Services.DesktopTheme.accent2Of(bar.themeId), 0.7)
                }
            }
        }
    }

    // mala: a string of prayer beads, told in gold up to the value, the guru
    // bead (meru) in the pigment at its head, with a tassel.
    Component {
        id: malaLook

        Item {
            id: mala
            anchors.fill: parent

            readonly property real span: width - 14
            readonly property int beads: Math.max(8, Math.floor(span / 9))
            readonly property color meru: Services.DesktopTheme.accent2Of(bar.themeId)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: mala.span
                height: 1
                color: Colors.withAlpha(bar.accent, 0.4)
            }

            Repeater {
                model: mala.beads

                Rectangle {
                    required property int index
                    readonly property bool told: (index + 0.5) / mala.beads <= bar.v
                    x: (index + 0.5) * mala.span / mala.beads - width / 2
                    y: (mala.height - height) / 2
                    width: 6
                    height: 6
                    radius: 3
                    color: told ? bar.accent : Colors.withAlpha(bar.accent, 0.16)
                    border.width: 1
                    border.color: told ? Qt.lighter(bar.accent, 1.25) : Colors.withAlpha(bar.accent, 0.45)
                }
            }

            Rectangle {
                x: mala.span + 1
                anchors.verticalCenter: parent.verticalCenter
                width: 9
                height: 9
                radius: 4.5
                color: mala.meru
                border.width: 1
                border.color: bar.accent
            }

            Repeater {
                model: 3

                Rectangle {
                    required property int index
                    x: mala.span + 5 + (index - 1) * 2.2
                    y: mala.height / 2 + 4
                    width: 1
                    height: 5 - Math.abs(index - 1)
                    color: mala.meru
                }
            }
        }
    }

    // posture: Sekiro's posture gauge: filled from the middle outwards,
    // gold turning orange as it nears breaking, the white tick at its
    // middle and chevrons at its reach.
    Component {
        id: postureLook

        Item {
            PostureGauge {
                anchors.fill: parent
                value: bar.v
                fromStart: bar.fromStart
                track: Colors.withAlpha("black", 0.45)
                line: Colors.withAlpha("#efe7d6", 0.24)
                mark: Colors.withAlpha("#f6f1e6", 0.85)
            }
        }
    }

    // sword: a sword drawn from its scabbard as far as the value: the hilt
    // at the start, the bared blade bright, the rest of it still sheathed
    // in leather of the tincture with a gilt locket at its mouth and a
    // chape at its tip.
    Component {
        id: swordLook

        Item {
            id: sword
            anchors.fill: parent

            readonly property real guard: 22
            readonly property real len: width - guard - 1
            readonly property real drawn: len * bar.v
            readonly property color steel: Services.DesktopTheme.accent2Of(bar.themeId)
            readonly property color gold: "#e3b24a"
            readonly property real mid: height / 2

            // The whole blade, most of it under the scabbard.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Colors.withAlpha("black", 0.55)
                    strokeWidth: 0.5
                    fillGradient: LinearGradient {
                        x1: 0
                        y1: sword.mid - 2.5
                        x2: 0
                        y2: sword.mid + 2.5
                        GradientStop { position: 0; color: Qt.lighter(sword.steel, 1.2) }
                        GradientStop { position: 0.5; color: sword.steel }
                        GradientStop { position: 0.52; color: Qt.darker(sword.steel, 1.35) }
                        GradientStop { position: 1; color: Qt.darker(sword.steel, 1.15) }
                    }
                    startX: sword.guard
                    startY: sword.mid - 2.5
                    PathLine { x: sword.width - 8; y: sword.mid - 2 }
                    PathLine { x: sword.width; y: sword.mid }
                    PathLine { x: sword.width - 8; y: sword.mid + 2 }
                    PathLine { x: sword.guard; y: sword.mid + 2.5 }
                    PathLine { x: sword.guard; y: sword.mid - 2.5 }
                }
            }

            Rectangle {
                x: sword.guard + 2
                y: sword.mid - 0.5
                width: Math.max(0, Math.min(sword.drawn, sword.len - 12) - 4)
                height: 1
                color: Qt.darker(sword.steel, 1.6)
            }

            // The scabbard, over what's still sheathed.
            Rectangle {
                visible: sword.drawn < sword.len - 1
                x: sword.guard + sword.drawn
                y: sword.mid - 3.5
                width: sword.len - sword.drawn + 1
                height: 7
                radius: 2
                color: Qt.hsla(Math.max(0, bar.accent.hslHue), 0.45, 0.2, 1)
                border.width: 0.5
                border.color: Colors.withAlpha("black", 0.7)

                Rectangle {
                    width: 3
                    height: parent.height
                    color: sword.gold
                }

                Rectangle {
                    anchors.right: parent.right
                    width: Math.min(7, parent.width)
                    height: parent.height
                    radius: 2
                    color: sword.gold
                }
            }

            // The hilt: pommel, grip and crossguard.
            Rectangle {
                x: 5
                y: sword.mid - 2
                width: sword.guard - 7
                height: 4
                color: "#3a2418"
            }

            Rectangle {
                y: sword.mid - 3.5
                width: 7
                height: 7
                radius: 3.5
                color: sword.gold
                border.width: 0.5
                border.color: Colors.withAlpha("black", 0.6)
            }

            Rectangle {
                x: sword.guard - 3
                y: sword.mid - 6
                width: 3
                height: 12
                radius: 1
                color: sword.gold
                border.width: 0.5
                border.color: Colors.withAlpha("black", 0.6)
            }
        }
    }

    // drip: Grimoire's: a vein of witchfire run along a fine channel of
    // bone, darker where it started and bright at its head, a drop
    // gathering under the head as if about to fall.
    Component {
        id: dripLook

        Item {
            id: vein
            anchors.fill: parent

            readonly property real mid: 4
            readonly property real head: Math.max(0, Math.min(width - 3, (width - 3) * bar.v))
            readonly property real r: 2.3

            Rectangle {
                y: vein.mid - 0.5
                width: parent.width
                height: 1
                color: Colors.withAlpha(Services.DesktopTheme.accent2Of(bar.themeId), 0.3)
            }

            Rectangle {
                visible: bar.v > 0
                y: vein.mid - 1.5
                width: vein.head + 1.5
                height: 3
                radius: 1.5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.darker(bar.accent, 1.9) }
                    GradientStop { position: 0.7; color: bar.accent }
                    GradientStop { position: 1; color: Qt.lighter(bar.accent, 1.3) }
                }
            }

            Shape {
                anchors.fill: parent
                visible: bar.v > 0
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0
                        y1: vein.mid
                        x2: 0
                        y2: vein.mid + 7.5
                        GradientStop { position: 0; color: bar.accent }
                        GradientStop { position: 1; color: Qt.darker(bar.accent, 1.5) }
                    }

                    startX: vein.head - 1.2
                    startY: vein.mid
                    PathCubic {
                        x: vein.head + vein.r
                        y: vein.mid + 5.2
                        control1X: vein.head - 0.4
                        control1Y: vein.mid + 2.6
                        control2X: vein.head + vein.r
                        control2Y: vein.mid + 3.6
                    }
                    PathArc {
                        x: vein.head - vein.r
                        y: vein.mid + 5.2
                        radiusX: vein.r
                        radiusY: vein.r
                        direction: PathArc.Clockwise
                    }
                    PathCubic {
                        x: vein.head - 1.2
                        y: vein.mid
                        control1X: vein.head - vein.r
                        control1Y: vein.mid + 3.6
                        control2X: vein.head - 1.8
                        control2Y: vein.mid + 2.6
                    }
                }
            }

            // Its head, lit.
            Rectangle {
                visible: bar.v > 0
                x: vein.head - 2
                y: vein.mid - 2
                width: 4
                height: 4
                radius: 2
                color: Qt.lighter(bar.accent, 1.45)
            }
        }
    }
}
