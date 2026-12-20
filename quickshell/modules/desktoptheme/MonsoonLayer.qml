pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.services as Services

// Kerala Monsoon foundation (Omarchy test branch).
// The real-time choreography belongs to ThemeLayer's finite boot animation.
// The drops are deliberately still: no timer, Canvas or screen sampling.
Item {
    id: root

    property real boot: 1
    property date now: new Date()
    property real pxScale: 1

    readonly property color leaf: Services.DesktopTheme.accentOf("monsoon")
    readonly property color brass: Services.DesktopTheme.accent2Of("monsoon")
    readonly property color pearl: "#EFFAF5"
    readonly property real pixel: 1 / Math.max(1, pxScale)

    opacity: Math.max(0, Math.min(1, boot))
    clip: true

    // Faint corner mist, leaving the centre and existing wallpaper clear.
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height * 0.20
        gradient: Gradient {
            GradientStop { position: 0; color: Colors.withAlpha(root.leaf, 0.13) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    // A reflected warm light at the waterline rather than a heavy tint.
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height * 0.16
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Colors.withAlpha(root.brass, 0.09) }
        }
    }

    // Hand-placed beads with varied size and shape: no random changes on
    // reload, no uniform grid, and no decorations in the middle of the view.
    Repeater {
        model: [
            { x: 0.031, y: 0.12, size: 23, stretch: 1.12 },
            { x: 0.065, y: 0.23, size: 11, stretch: 1.00 },
            { x: 0.019, y: 0.38, size: 16, stretch: 1.22 },
            { x: 0.090, y: 0.080, size: 9, stretch: 1.16 },
            { x: 0.043, y: 0.67, size: 15, stretch: 1.07 },
            { x: 0.091, y: 0.85, size: 12, stretch: 1.24 },
            { x: 0.923, y: 0.10, size: 20, stretch: 1.10 },
            { x: 0.970, y: 0.18, size: 13, stretch: 1.28 },
            { x: 0.985, y: 0.33, size: 10, stretch: 1.18 },
            { x: 0.943, y: 0.44, size: 17, stretch: 1.14 },
            { x: 0.972, y: 0.71, size: 22, stretch: 1.20 },
            { x: 0.911, y: 0.86, size: 9, stretch: 1.08 }
        ]

        Item {
            id: bead
            required property var modelData
            width: Math.max(3, modelData.size * root.pixel)
            height: width * modelData.stretch
            x: root.width * modelData.x - width / 2
            y: root.height * modelData.y - height / 2

            // A slight dark contact edge gives the clear bead depth.
            Rectangle {
                x: bead.width * 0.07
                y: bead.height * 0.10
                width: bead.width
                height: bead.height
                radius: width / 2
                color: Colors.withAlpha("#081712", 0.16)
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                border.width: Math.max(0.7, root.pixel)
                border.color: Colors.withAlpha(root.pearl, 0.35)
                gradient: Gradient {
                    GradientStop { position: 0; color: Colors.withAlpha(root.pearl, 0.23) }
                    GradientStop { position: 0.43; color: Colors.withAlpha(root.leaf, 0.04) }
                    GradientStop { position: 0.78; color: Colors.withAlpha(root.leaf, 0.12) }
                    GradientStop { position: 1; color: Colors.withAlpha(root.pearl, 0.30) }
                }
            }

            // Small soft reflection, not an opaque white spot.
            Rectangle {
                x: bead.width * 0.19
                y: bead.height * 0.16
                width: bead.width * 0.36
                height: Math.max(root.pixel, bead.height * 0.16)
                radius: height / 2
                rotation: -32
                color: Colors.withAlpha(root.pearl, 0.49)
            }
        }
    }
}
