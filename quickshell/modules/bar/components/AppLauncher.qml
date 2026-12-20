import QtQuick
import qs.components
import qs.services as Services

// The existing launcher, opened explicitly on this bar's output.
// Independent of the edge launcher's hover/click setting.
BarPill {
    id: pill

    text: "\uf00a"
    horizontalPadding: 18
    interactive: true
    cursorShape: Qt.PointingHandCursor

    onClicked: Services.Opening.requested("launcher", "toggle",
        { monitorName: pill.monitorName })
}
