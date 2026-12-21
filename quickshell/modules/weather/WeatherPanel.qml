// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.services as Services
import qs.colors
import qs.components

// A native panel hosted by shell.qml's existing full-screen panels surface.
// Display and location selection share the Weather singleton.
Item {
    id: root
    anchors.fill: parent
    visible: false

    property bool opened: false
    property int currentTab: 0

    readonly property var weather: Services.Weather
    readonly property color accent: Services.DesktopTheme.accent
    readonly property bool fromLeft: Services.BarLayout.atLeft
    readonly property real openX: fromLeft ? 0 : root.width - panel.width
    readonly property real closedX: fromLeft ? -panel.width : root.width
    property bool waiting: false

    function close() {
        opened = false
    }

    function chooseTab(index) {
        root.currentTab = index
        if (index === 1)
            Qt.callLater(() => {
                if (root.opened && root.currentTab === 1)
                    searchField.forceActiveFocus()
            })
    }

    onOpenedChanged: {
        if (opened) {
            visible = true
            closeAnim.stop()
            panel.x = root.closedX
            scrim.opacity = 0
            root.waiting = true
            frameFallback.restart()
            focusScope.forceActiveFocus()
            // Straight to the search until a city is chosen.
            root.chooseTab(weather.hasLocation ? 0 : 1)
            weather.refresh(false)
        } else {
            root.waiting = false
            frameFallback.stop()
            openAnim.stop()
            closeAnim.restart()
        }
    }

    function slideIn() {
        if (!root.waiting || !root.opened)
            return
        root.waiting = false
        frameFallback.stop()
        openAnim.restart()
    }

    Connections {
        target: root.Window.window
        enabled: root.waiting
        function onFrameSwapped() {
            if (root.Window.window && root.Window.window.width >= root.width)
                root.slideIn()
        }
    }

    Timer {
        id: frameFallback
        interval: 250
        onTriggered: root.slideIn()
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Colors.scrim
        opacity: 0
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Card {
        id: panel
        width: Math.min(400, root.width)
        height: Math.max(1, Math.min(580, root.height
            - Services.BarLayout.reserveTop - Services.BarLayout.reserveBottom))
        x: root.closedX
        y: Services.BarLayout.atBottom
            ? root.height - height - Services.BarLayout.reserveBottom
            : Services.BarLayout.reserveTop
        radius: Services.DesktopTheme.rad(22)
        color: Colors.surface_container

        PanelDecor {
            radius: panel.radius
            title: "weather"
        }

        // Absorb presses on the panel rather than passing them to the scrim.
        MouseArea {
            anchors.fill: parent
        }

        FocusScope {
            id: focusScope
            anchors.fill: parent
            focus: root.opened

            Keys.onEscapePressed: root.close()

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Item {
                    id: tabBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48

                    Row {
                        anchors.fill: parent

                        Repeater {
                            model: ["Conditions", "Locations"]

                            delegate: Item {
                                id: tab
                                required property int index
                                required property string modelData

                                width: tabBar.width / 2
                                height: tabBar.height

                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: tab.index === 0 ? 2 : 14
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: -2
                                    spacing: 2

                                    StyledText {
                                        text: tab.modelData
                                        font.pixelSize: 17
                                        font.weight: root.currentTab === tab.index
                                            ? Font.DemiBold : Font.Medium
                                        color: root.currentTab === tab.index
                                            ? Colors.on_surface : Colors.on_surface_variant
                                    }

                                    StyledText {
                                        width: parent.width
                                        text: tab.index === 0
                                            ? root.weather.locationName : "Find a city"
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.pixelSize: 11
                                        color: root.currentTab === tab.index
                                            ? root.accent : Colors.on_surface_variant
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.chooseTab(tab.index)
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Colors.withAlpha(Colors.outline_variant, 0.8)
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        x: root.currentTab * tabBar.width / 2
                        width: tabBar.width / 2
                        height: 2
                        radius: Services.DesktopTheme.rad(1)
                        color: root.accent
                        Behavior on x {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Flickable {
                    id: conditionsView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.currentTab === 0
                    clip: true
                    contentWidth: width
                    contentHeight: conditionsColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    ColumnLayout {
                        id: conditionsColumn
                        width: conditionsView.width
                        spacing: 10

                        Card {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 166
                            radius: Services.DesktopTheme.rad(18)
                            color: Colors.surface_container_low

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 13
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: root.weather.busy
                                            ? "Updating…"
                                            : root.weather.available ? "CURRENT CONDITIONS" : "WEATHER"
                                        color: Colors.on_surface_variant
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        font.letterSpacing: 1
                                    }

                                    ActionButton {
                                        text: "↻"
                                        enabled: !root.weather.busy
                                        onClicked: root.weather.refresh(false)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 14

                                    StyledText {
                                        text: root.weather.glyph
                                        font.pixelSize: 49
                                        color: root.accent
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 2

                                        StyledText {
                                            text: root.weather.temperatureLabel
                                            font.pixelSize: 34
                                            font.weight: Font.DemiBold
                                            color: root.accent
                                        }
                                        StyledText {
                                            Layout.fillWidth: true
                                            text: root.weather.available
                                                ? root.weather.condition.label : "No reading yet"
                                            color: Colors.on_surface
                                            font.pixelSize: 15
                                            elide: Text.ElideRight
                                        }
                                        StyledText {
                                            Layout.fillWidth: true
                                            text: root.weather.available
                                                ? "Feels like " + root.weather.formatValue(
                                                    root.weather.observation.apparent_temperature, "°C")
                                                : root.weather.hasLocation ? "Waiting for weather data"
                                                    : "Choose a city under Locations"
                                            color: Colors.on_surface_variant
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: root.weather.locationName
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    font.pixelSize: 12
                                    color: Colors.on_surface_variant
                                }
                            }
                        }

                        Card {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 82
                            radius: Services.DesktopTheme.rad(12)
                            color: Colors.surface_container_low

                            GridLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                columns: 3
                                columnSpacing: 8

                                Metric {
                                    label: "HUMIDITY"
                                    value: root.weather.formatValue(
                                        root.weather.observation?.relative_humidity_2m, "%")
                                }
                                Metric {
                                    label: "WIND"
                                    value: root.weather.formatValue(
                                        root.weather.observation?.wind_speed_10m, " km/h")
                                }
                                Metric {
                                    label: "HIGH / LOW"
                                    value: root.weather.formatValue(
                                        root.weather.forecast[0]?.high, "°")
                                        + " / " + root.weather.formatValue(
                                            root.weather.forecast[0]?.low, "°")
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                text: "THREE-DAY FORECAST"
                                font.pixelSize: 11
                                font.letterSpacing: 1
                                color: Colors.on_surface_variant
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Colors.outline_variant
                            }
                        }

                        Card {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.weather.forecast.length
                                ? root.weather.forecast.length * 37 + 12 : 52
                            radius: Services.DesktopTheme.rad(12)
                            color: Colors.surface_container_low

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 0

                                StyledText {
                                    Layout.fillWidth: true
                                    visible: root.weather.forecast.length === 0
                                    text: root.weather.busy ? "Loading forecast…" : "Forecast unavailable"
                                    color: Colors.on_surface_variant
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: 12
                                }

                                Repeater {
                                    model: root.weather.forecast

                                    delegate: Item {
                                        id: dayRow
                                        required property int index
                                        required property var modelData

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 37

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 9
                                            anchors.rightMargin: 9
                                            spacing: 8

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: root.weather.formatDay(dayRow.modelData.date, dayRow.index)
                                                color: Colors.on_surface
                                                font.pixelSize: 13
                                                elide: Text.ElideRight
                                            }
                                            StyledText {
                                                text: String.fromCodePoint(
                                                    root.weather.describe(dayRow.modelData.code, true).glyph)
                                                color: root.accent
                                                font.pixelSize: 20
                                            }
                                            StyledText {
                                                text: root.weather.formatValue(dayRow.modelData.low, "°")
                                                    + "  /  " + root.weather.formatValue(dayRow.modelData.high, "°")
                                                color: Colors.on_surface
                                                font.pixelSize: 13
                                            }
                                        }

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: 1
                                            visible: dayRow.index < root.weather.forecast.length - 1
                                            color: Colors.withAlpha(Colors.outline_variant, 0.7)
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Updated: " + root.weather.updatedLabel
                                + (root.weather.lastError ? " · " + root.weather.lastError : "")
                            color: root.weather.lastError ? Colors.tertiary : Colors.on_surface_variant
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                ColumnLayout {
                    id: locationsView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.currentTab === 1
                    spacing: 10

                    Card {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 72
                        radius: Services.DesktopTheme.rad(12)
                        color: Colors.surface_container_low
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 2
                            StyledText {
                                text: "SELECTED LOCATION"
                                color: Colors.on_surface_variant
                                font.pixelSize: 11
                                font.letterSpacing: 1
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: root.weather.locationName
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: root.accent
                                font.pixelSize: 16
                                font.weight: Font.Medium
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        StyledTextField {
                            id: searchField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            leftPadding: 12
                            placeholderText: "Search city or region…"
                            text: root.weather.searchQuery
                            selectByMouse: true
                            onAccepted: root.weather.search(text)
                            Keys.onEscapePressed: root.close()
                        }

                        ActionButton {
                            text: root.weather.searching ? "…" : "Search"
                            enabled: !root.weather.searching && searchField.text.trim().length >= 2
                            onClicked: root.weather.search(searchField.text)
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.weather.searching ? "Searching…"
                            : root.weather.searchError || (root.weather.searchResults.length
                                ? "MATCHING LOCATIONS" : root.weather.hasLocation
                                    ? "Search by city name to change the weather location."
                                    : "Search for your city to see its weather.")
                        color: Colors.on_surface_variant
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    ListView {
                        id: resultsList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: root.weather.searchResults
                        ScrollBar.vertical: ScrollBar {}

                        delegate: Card {
                            id: locationRow
                            required property var modelData
                            width: resultsList.width
                            height: 58
                            radius: Services.DesktopTheme.rad(10)
                            color: resultMouse.containsMouse ? Colors.surface_container : Colors.surface_container_low

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 12
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                StyledText {
                                    width: parent.width
                                    text: locationRow.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: Colors.on_surface
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                }
                                StyledText {
                                    width: parent.width
                                    text: [locationRow.modelData.region, locationRow.modelData.country]
                                        .filter(s => s).join(", ")
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: Colors.on_surface_variant
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                id: resultMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.weather.selectLocation(locationRow.modelData))
                                        root.chooseTab(0)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ActionButton {
                        Layout.fillWidth: true
                        text: root.currentTab === 0 ? "Open-Meteo" : "GeoNames"
                        onClicked: Qt.openUrlExternally(root.currentTab === 0
                            ? "https://open-meteo.com/" : "https://www.geonames.org/")
                    }
                    ActionButton {
                        text: "CC BY 4.0"
                        onClicked: Qt.openUrlExternally("https://creativecommons.org/licenses/by/4.0/")
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.currentTab === 0
                        ? "Weather data by Open-Meteo · values rounded"
                        : "Location data by GeoNames via Open-Meteo"
                    color: Colors.on_surface_variant
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }
        }
    }

    component ActionButton: Button {
        id: action
        implicitHeight: 30
        leftPadding: 12
        rightPadding: 12
        contentItem: StyledText {
            text: action.text
            color: action.enabled ? root.accent : Colors.on_surface_variant
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: action.enabled ? 1 : 0.65
        }
        background: Rectangle {
            radius: Services.DesktopTheme.rad(7)
            color: action.hovered || action.activeFocus
                ? Colors.withAlpha(root.accent, 0.10) : "transparent"
            border.width: 1
            border.color: Colors.withAlpha(root.accent, action.enabled ? 0.6 : 0.25)
        }
    }

    component Metric: ColumnLayout {
        id: metric
        required property string label
        required property string value

        Layout.fillWidth: true
        spacing: 6
        StyledText {
            Layout.fillWidth: true
            text: metric.label
            font.pixelSize: 10
            color: Colors.on_surface_variant
            elide: Text.ElideRight
        }
        StyledText {
            Layout.fillWidth: true
            text: metric.value
            font.pixelSize: 14
            font.weight: Font.Medium
            color: root.accent
            elide: Text.ElideRight
        }
    }

    ParallelAnimation {
        id: openAnim
        NumberAnimation {
            target: scrim; property: "opacity"
            to: 0.42; duration: 240; easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: panel; property: "x"
            to: root.openX; duration: 300; easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: closeAnim
        NumberAnimation {
            target: scrim; property: "opacity"
            to: 0; duration: 200; easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: panel; property: "x"
            to: root.closedX; duration: 260; easing.type: Easing.InCubic
        }
        onFinished: if (!root.opened) root.visible = false
    }
}
