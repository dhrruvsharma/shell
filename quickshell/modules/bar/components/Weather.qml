// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import qs.components
import qs.services as Services

BarPill {
    id: pill

    readonly property var weather: Services.Weather
    text: weather.glyph + " " + weather.temperatureLabel
    horizontalPadding: 18
    interactive: true
    cursorShape: Qt.PointingHandCursor

    // Deliberately click-only; the panel contains a text input.
    onClicked: Services.Opening.clicked("weather", null, monitorName)
}
