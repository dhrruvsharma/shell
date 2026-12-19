// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string locationName: config.location
    readonly property bool requested: BarSettings.shown("weather")
    readonly property bool busy: fetch.running

    property bool available: false
    property real temperature: 0
    property int weatherCode: -1
    property bool daylight: true
    property string lastError: ""
    property double lastUpdated: 0
    property double lastAttempt: 0

    readonly property bool stale: available && lastError !== ""
    readonly property var condition: describe(weatherCode, daylight)
    readonly property string glyph: String.fromCodePoint(condition.glyph)

    readonly property string temperatureLabel: available
        ? (stale ? "~" : "") + Math.round(temperature) + "°C"
        : busy ? "…" : "--°C"

    readonly property string updatedLabel: lastUpdated > 0
        ? Qt.formatDateTime(new Date(lastUpdated), "MMM d, hh:mm")
        : "Not yet updated"

    function describe(code, day) {
        if (code === 0)
            return { glyph: day ? 0xF0599 : 0xF0594, label: "Clear" }

        if (code === 1 || code === 2)
            return { glyph: 0xF0595, label: "Partly cloudy" }

        if (code === 3)
            return { glyph: 0xF0590, label: "Overcast" }

        if (code === 45 || code === 48)
            return { glyph: 0xF0591, label: "Fog" }

        if (code >= 51 && code <= 57)
            return { glyph: 0xF0597, label: "Drizzle" }

        if (code >= 61 && code <= 67)
            return { glyph: 0xF0597, label: "Rain" }

        if (code >= 71 && code <= 77)
            return { glyph: 0xF0598, label: "Snow" }

        if (code >= 80 && code <= 82)
            return { glyph: 0xF0597, label: "Rain showers" }

        if (code === 85 || code === 86)
            return { glyph: 0xF0598, label: "Snow showers" }

        if (code >= 95 && code <= 99)
            return { glyph: 0xF0593, label: "Thunderstorm" }

        return { glyph: 0xF0590, label: "Unknown conditions" }
    }

    function refresh() {
        if (!root.requested || fetch.running)
            return

        if (Date.now() - root.lastAttempt < 30000)
            return

        if (Math.abs(config.latitude) > 90
            || Math.abs(config.longitude) > 180) {
            root.lastError = "Invalid location coordinates"
            return
        }

        root.lastAttempt = Date.now()
        fetch.running = true
    }

    function accept(raw) {
        try {
            const current = JSON.parse(raw).current

            if (!current
                || !Number.isFinite(current.temperature_2m)
                || !Number.isFinite(current.weather_code))
                throw new Error("Missing weather data")

            root.temperature = current.temperature_2m
            root.weatherCode = current.weather_code
            root.daylight = current.is_day === 1
            root.lastUpdated = Date.now()
            root.available = true
            root.lastError = ""
        } catch (e) {
            root.lastError = "Weather data unavailable"
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/weather.json"
        blockLoading: true
        printErrors: false

        adapter: JsonAdapter {
            id: config
            property string location: "Mississauga, Ontario"
            property real latitude: 43.58566
            property real longitude: -79.65711
            property int refreshMinutes: 30
        }
    }

    Timer {
        interval: Math.max(15, Math.min(180, config.refreshMinutes)) * 60000
        running: root.requested
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: fetch

        command: [
            "/usr/bin/curl",
            "--silent", "--show-error", "--fail",
            "--connect-timeout", "8",
            "--max-time", "15",
            "--get",
            "--data-urlencode", "latitude=" + config.latitude,
            "--data-urlencode", "longitude=" + config.longitude,
            "--data-urlencode", "current=temperature_2m,weather_code,is_day",
            "--data-urlencode", "temperature_unit=celsius",
            "--data-urlencode", "timezone=auto",
            "https://api.open-meteo.com/v1/forecast"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.accept(text)
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.lastError = "Weather update failed"
        }
    }
}
