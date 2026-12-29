import QtQuick
import QtQuick.Controls
import qs.modules.customizer

// Where the sheet has got to: a bead on the thread down its right edge,
// which can be pulled along it.
ScrollBar {
    id: bead

    required property Flickable view

    // In from the edge of a ragged sheet.
    x: bead.view.width - (ScrollStyle.make.deckle ?? 0)
    y: 4
    height: bead.view.height - 8
    width: 10
    policy: ScrollBar.AsNeeded
    minimumSize: 0.07
    padding: 0
    visible: bead.size < 0.999

    background: Item {}
    contentItem: Item {
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: bead.hovered || bead.pressed ? 6 : 4
            height: parent.height
            radius: width / 2
            color: BookStyle.accent
            opacity: bead.pressed ? 1 : bead.hovered ? 0.85 : 0.45

            Behavior on width {
                NumberAnimation {
                    duration: 140
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: 140
                }
            }
        }
    }
}
