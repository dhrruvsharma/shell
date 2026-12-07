pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.modules.control
import qs.services as Services

// The launcher's forms by name (the wheel, the trie, the card catalogue),
// the one in use underlined; a click switches, as Ctrl+Tab does. Every
// launcher scene puts it at the top right.
Row {
    id: sw

    property color accent: Colors.primary
    property color light: Colors.on_surface

    spacing: 18

    Repeater {
        model: Services.LauncherStyle.styles

        Text {
            id: styleName
            required property var modelData
            readonly property bool on: Services.LauncherStyle.style === modelData.id
            text: ControlStyle.label(modelData.label)
            font.family: ControlStyle.ui
            font.pixelSize: 13
            font.letterSpacing: Math.min(3, ControlStyle.labelSpacing)
            font.capitalization: ControlStyle.caps
            font.weight: on ? Font.DemiBold : Font.Normal
            color: on ? sw.accent : Colors.withAlpha(sw.light, styleMouse.containsMouse ? 0.85 : 0.5)

            Rectangle {
                anchors.top: parent.bottom
                anchors.topMargin: 4
                width: parent.width
                height: 2
                color: sw.accent
                visible: styleName.on
            }

            MouseArea {
                id: styleMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Services.LauncherStyle.setStyle(styleName.modelData.id)
            }
        }
    }

    Text {
        text: "ctrl ⇥"
        font.family: ControlStyle.mono
        font.pixelSize: 11
        color: Colors.withAlpha(sw.light, 0.35)
    }
}
