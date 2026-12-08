pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.components
import qs.modules.lock
import qs.services

// One of a few, side by side in a rounded strip (the picker's settings:
// its look, and what setting a wallpaper does). `options` are
// { key, label, icon }.
Rectangle {
    id: opts

    property real u: 1
    property var options: []
    property string value
    property color ink: Colors.on_surface
    property color muted: Colors.on_surface_variant
    property color accent: Colors.primary
    property color accentInk: Colors.on_primary

    signal picked(string key)

    height: 40 * u
    radius: DesktopTheme.rad(12) * u
    color: Colors.withAlpha(ink, 0.06)
    border.width: 1
    border.color: Colors.withAlpha(ink, 0.12)

    Row {
        anchors.fill: parent
        anchors.margins: 4 * opts.u
        spacing: 4 * opts.u

        Repeater {
            model: opts.options

            ClickableRect {
                id: opt

                required property var modelData
                readonly property bool current: opts.value === modelData.key

                width: (opts.width - 8 * opts.u - (opts.options.length - 1) * 4 * opts.u) / Math.max(1, opts.options.length)
                height: parent.height
                radius: Math.max(0, opts.radius - 4 * opts.u)
                color: current ? opts.accent : opt.hovered ? Colors.withAlpha(opts.ink, 0.08) : "transparent"
                cursorShape: Qt.PointingHandCursor
                onClicked: opts.picked(modelData.key)

                Row {
                    anchors.centerIn: parent
                    spacing: 6 * opts.u

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: opt.modelData.icon
                        filled: opt.current
                        font.pixelSize: 16 * opts.u
                        color: opt.current ? opts.accentInk : opts.muted
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: opt.modelData.label
                        font.pixelSize: 12 * opts.u
                        font.weight: Font.DemiBold
                        color: opt.current ? opts.accentInk : opts.ink
                    }
                }
            }
        }
    }
}
