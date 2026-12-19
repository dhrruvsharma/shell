// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import qs.components
import qs.services as Services

BarPill {
    id: bell

    readonly property int notificationCount: Services.Notification.history.length

    text: (Services.Notification.dnd ? "\uf1f6" : "\uf0f3")
        + (bell.notificationCount > 0
            ? " " + (bell.notificationCount > 99 ? "99+" : bell.notificationCount)
            : "")

    horizontalPadding: 18
    interactive: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
        Services.EdgeLine.showPanel("notifications")
        Services.EdgeLine.setOpen(true)
    }
}
