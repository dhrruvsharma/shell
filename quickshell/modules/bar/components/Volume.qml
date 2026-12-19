import QtQuick
import qs.components
import qs.services as Services

BarPill {
    text: "\uf026 " + Math.round(Services.Volume.volume * 100) + "%"
    horizontalPadding: 20
    maxWidth: 160

    interactive: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
        Services.EdgeLine.showPanel("sound")
        Services.EdgeLine.setOpen(true)
    }
}
