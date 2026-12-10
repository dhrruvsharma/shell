import QtQuick
import qs.colors
import qs.components

// A round button on the avatar wheel's rim, its label showing on hover
// (to its left, or above it with labelAbove).
Item {
    id: rb

    property string icon
    property string tip
    property bool labelAbove: false
    signal clicked()

    width: 38
    height: 38
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: rbMa.containsMouse && rb.enabled ? Colors.primary : Colors.surface_container_high
        border.width: 1
        border.color: Colors.withAlpha(Colors.outline_variant, 0.7)
        Behavior on color { ColorAnimation { duration: 140 } }
    }
    MaterialIcon {
        anchors.centerIn: parent
        text: rb.icon
        font.pixelSize: 18
        color: rbMa.containsMouse && rb.enabled ? Colors.on_primary : Colors.primary
    }
    StyledText {
        visible: rbMa.containsMouse && rb.tip !== ""
        text: rb.tip
        font.pixelSize: 10
        color: Colors.on_surface
        x: rb.labelAbove ? (rb.width - implicitWidth) / 2 : -implicitWidth - 8
        y: rb.labelAbove ? -implicitHeight - 6 : (rb.height - implicitHeight) / 2
    }
    MouseArea {
        id: rbMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: rb.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (rb.enabled) rb.clicked()
    }
}
