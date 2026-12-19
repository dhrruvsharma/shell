// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import qs.components
import qs.services as Services

BarPill {
    id: pill

    readonly property var weather: Services.Weather

    text: weather.glyph + " " + weather.temperatureLabel

    horizontalPadding: 18
    interactive: true
    cursorShape: Qt.PointingHandCursor

    onClicked: weather.refresh()

    HoverHandler {
        id: weatherHover
    }

    ToolTip.visible: weatherHover.hovered && !pill.preview
    ToolTip.delay: 500
    ToolTip.timeout: 8000
    ToolTip.text: weather.locationName
        + "\n" + weather.condition.label
        + "\nUpdated: " + weather.updatedLabel
        + (weather.lastError !== "" ? "\n" + weather.lastError : "")
        + "\nWeather data by Open-Meteo.com"
        + "\nClick to refresh · Right-click for source"

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: !pill.preview
        onClicked: sources.popup()
    }

    Menu {
        id: sources

        MenuItem {
            text: "Weather data by Open-Meteo.com"
            onTriggered: Qt.openUrlExternally("https://open-meteo.com/")
        }

        MenuItem {
            text: "CC BY 4.0 — temperature rounded"
            onTriggered: Qt.openUrlExternally(
                "https://creativecommons.org/licenses/by/4.0/"
            )
        }
    }
}
