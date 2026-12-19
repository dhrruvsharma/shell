// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import qs.components
import qs.services as Services

BarPill {
    text: "\uf011"
    horizontalPadding: 18
    interactive: true
    cursorShape: Qt.PointingHandCursor

    onClicked: Services.EdgeLine.request("power")
}
