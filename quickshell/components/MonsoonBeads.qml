pragma ComponentBehavior: Bound
import QtQuick

// Monsoon rain beads (Omarchy test branch).
// A few clear, still beads on the outer edge of a glass surface.
// They are purely decorative and are always behind the bar's content.
Item {
    id: root

    property string form: "pill" // pill | upright | band
    property color tint: "transparent"
    property real strength: 1

    opacity: Math.max(0, Math.min(1, strength))
    clip: true

    readonly property var pillPattern: [
        { side: 0, size: 4.8, stretch: 1.25, tilt: -18 },
        { side: 1, size: 3.9, stretch: 1.16, tilt: 16 }
    ]
    readonly property var compactBandPattern: [
        { at: 0.24, size: 5.6, stretch: 1.22, tilt: -14 },
        { at: 0.72, size: 4.3, stretch: 1.12, tilt: 12 }
    ]
    readonly property var longBandPattern: [
        { at: 0.065, size: 5.3, stretch: 1.18, tilt: -18 },
        { at: 0.174, size: 3.7, stretch: 1.25, tilt: 13 },
        { at: 0.287, size: 5.9, stretch: 1.19, tilt: -12 },
        { at: 0.294, size: 3.2, stretch: 1.10, tilt: 8 },
        { at: 0.463, size: 4.5, stretch: 1.23, tilt: 14 },
        { at: 0.637, size: 5.2, stretch: 1.14, tilt: -10 },
        { at: 0.821, size: 4.2, stretch: 1.15, tilt: 8 },
        { at: 0.924, size: 5.6, stretch: 1.21, tilt: -13 }
    ]

    Repeater {
        model: root.form === "band"
            ? (root.width >= 700 ? root.longBandPattern : root.compactBandPattern)
            : root.pillPattern

        Item {
            id: bead
            required property var modelData

            // Small drops fit between the original pill border and label,
            // without enlarging the atom or covering the glyphs.
            width: Math.min(modelData.size, root.height * 0.25, root.width * 0.25)
            height: width * modelData.stretch
            rotation: modelData.tilt

            readonly property real margin: Math.min(root.height, root.width) * 0.5
            x: root.form === "band"
                ? margin + modelData.at * Math.max(0, root.width - 2 * margin) - width / 2
                : root.form === "upright"
                    ? (modelData.side === 0 ? 2.0 : root.width - width - 2.0)
                    : (modelData.side === 0 ? 2.6 : root.width - width - 2.6)
            y: root.form === "band"
                ? Math.max(1.0, 4.9 - height / 2)
                : root.form === "upright"
                    ? (modelData.side === 0 ? root.height * 0.36 : root.height * 0.64) - height / 2
                    : (modelData.side === 0 ? root.height * 0.43 : root.height * 0.59) - height / 2

            // Dark contact edge makes the bead look raised rather than like
            // a solid dot. All local reflections fade with bar opacity.
            Rectangle {
                x: bead.width * 0.12
                y: bead.height * 0.13
                width: bead.width
                height: bead.height
                radius: width / 2
                color: Qt.rgba(0.025, 0.07, 0.045, 0.40)
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                border.width: 1
                border.color: Qt.rgba(0.91, 0.99, 0.95, 0.40)
                gradient: Gradient {
                    GradientStop { position: 0.00; color: Qt.rgba(0.92, 1.00, 0.96, 0.52) }
                    GradientStop { position: 0.38; color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.09) }
                    GradientStop { position: 0.69; color: Qt.rgba(0.04, 0.12, 0.08, 0.19) }
                    GradientStop { position: 1.00; color: Qt.rgba(0.89, 0.98, 0.93, 0.49) }
                }
            }
            Rectangle {
                x: bead.width * 0.19
                y: bead.height * 0.18
                width: bead.width * 0.40
                height: Math.max(1, bead.height * 0.16)
                radius: height / 2
                rotation: -25
                color: Qt.rgba(0.97, 1, 0.98, 0.83)
            }
        }
    }
}
