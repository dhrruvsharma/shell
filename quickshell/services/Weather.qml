// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // No city until you choose one: nothing is fetched before that.
    readonly property bool hasLocation: config.location !== ""
    readonly property string locationName: root.hasLocation ? config.location : "No location set"
    readonly property bool requested: BarSettings.shown("weather")
    readonly property bool busy: fetch.running
    readonly property bool searching: geocode.running

    property var observation: null
    property var forecast: []
    property string lastError: ""
    property double lastUpdated: 0
    property double lastAttempt: 0
    property int locationRevision: 0
    property int fetchRevision: -1

    property string searchQuery: ""
    property var searchResults: []
    property string searchError: ""

    readonly property bool available: observation !== null
    readonly property bool stale: available && lastError !== ""
    readonly property int weatherCode: available ? observation.weather_code : -1
    readonly property bool daylight: !available || observation.is_day === 1
    readonly property var condition: describe(weatherCode, daylight)
    readonly property string glyph: String.fromCodePoint(hasLocation ? condition.glyph : 0xF034E)
    readonly property string temperatureLabel: !hasLocation ? "Set city" : available
        ? (stale ? "~" : "") + formatValue(observation.temperature_2m, "°C")
        : (busy ? "…" : "--°C")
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
        if ([56, 57, 66, 67].includes(code))
            return { glyph: 0xF0597, label: "Freezing rain or drizzle" }
        if (code >= 51 && code <= 55)
            return { glyph: 0xF0597, label: "Drizzle" }
        if (code >= 61 && code <= 65)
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

    function formatValue(value, suffix) {
        return Number.isFinite(value) ? Math.round(value) + suffix : "—"
    }

    function formatDay(date, index) {
        if (index === 0)
            return "Today"
        if (index === 1)
            return "Tomorrow"
        // Use local noon to avoid a UTC date rolling back in western time zones.
        const parts = String(date).split("-").map(Number)
        if (parts.length !== 3)
            return String(date)
        return Qt.formatDate(new Date(parts[0], parts[1] - 1, parts[2], 12), "dddd")
    }

    function validCoordinates(lat, lon) {
        return Number.isFinite(lat) && Number.isFinite(lon)
            && Math.abs(lat) <= 90 && Math.abs(lon) <= 180
    }

    function refresh(force) {
        if (!root.requested || !root.hasLocation || fetch.running)
            return
        if (!force && Date.now() - root.lastAttempt < 30000)
            return
        if (!validCoordinates(config.latitude, config.longitude)) {
            root.lastError = "Invalid location coordinates"
            return
        }

        root.lastAttempt = Date.now()
        root.fetchRevision = root.locationRevision
        fetch.running = true
    }

    function acceptWeather(raw) {
        // A response for the previous city must never overwrite the new one.
        if (root.fetchRevision !== root.locationRevision)
            return

        try {
            const data = JSON.parse(raw)
            const current = data.current
            if (!current || !Number.isFinite(current.temperature_2m)
                || !Number.isFinite(current.weather_code))
                throw new Error("Missing current weather")

            const days = data.daily
            const next = []
            if (days && Array.isArray(days.time)) {
                for (let i = 0; i < Math.min(3, days.time.length); i++) {
                    next.push({
                        date: days.time[i],
                        high: days.temperature_2m_max?.[i],
                        low: days.temperature_2m_min?.[i],
                        code: days.weather_code?.[i] ?? -1
                    })
                }
            }
            root.observation = current
            root.forecast = next
            root.lastUpdated = Date.now()
            root.lastError = ""
        } catch (e) {
            root.lastError = "Weather data unavailable"
        }
    }

    function search(query) {
        if (geocode.running)
            return

        const value = String(query).trim()
        root.searchQuery = value
        root.searchResults = []
        root.searchError = ""
        if (value.length < 2) {
            root.searchError = "Enter at least two characters."
            return
        }
        geocode.running = true
    }

    function acceptLocations(raw) {
        try {
            const reply = JSON.parse(raw)
            if (reply.error)
                throw new Error("Search failed")
            const results = Array.isArray(reply.results) ? reply.results : []
            root.searchResults = results
                .filter(p => p.name && root.validCoordinates(p.latitude, p.longitude))
                .map(p => ({
                    name: String(p.name),
                    region: String(p.admin1 || ""),
                    country: String(p.country || p.country_code || ""),
                    latitude: p.latitude,
                    longitude: p.longitude
                }))
            root.searchError = root.searchResults.length ? "" : "No matching locations."
        } catch (e) {
            root.searchResults = []
            root.searchError = "Location search unavailable."
        }
    }

    function selectLocation(place) {
        if (!place || !validCoordinates(place.latitude, place.longitude))
            return false

        const name = [place.name, place.region, place.country]
            .filter((s, i, all) => s && all.indexOf(s) === i)
            .join(", ")

        root.locationRevision++
        // The name last: it's what makes the location count as set.
        config.latitude = place.latitude
        config.longitude = place.longitude
        config.location = name

        root.observation = null
        root.forecast = []
        root.lastUpdated = 0
        root.lastAttempt = 0
        root.lastError = ""

        settingsFile.writeAdapter()
        // If an old request is in flight its exit handler starts this one.
        root.refresh(true)
        return true
    }

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/weather.json"
        blockLoading: true
        printErrors: false

        adapter: JsonAdapter {
            id: config
            property string location: ""
            property real latitude: 0
            property real longitude: 0
            property int refreshMinutes: 30
        }
    }

    Timer {
        interval: Math.max(15, Math.min(180, config.refreshMinutes)) * 60000
        running: root.requested
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(false)
    }

    Process {
        id: fetch
        command: [
            "/usr/bin/curl",
            "--silent", "--show-error", "--fail",
            "--connect-timeout", "8", "--max-time", "15",
            "--get",
            "--data-urlencode", "latitude=" + config.latitude,
            "--data-urlencode", "longitude=" + config.longitude,
            "--data-urlencode", "current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day",
            "--data-urlencode", "daily=weather_code,temperature_2m_max,temperature_2m_min",
            "--data-urlencode", "forecast_days=3",
            "--data-urlencode", "temperature_unit=celsius",
            "--data-urlencode", "wind_speed_unit=kmh",
            "--data-urlencode", "timezone=auto",
            "https://api.open-meteo.com/v1/forecast"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.acceptWeather(text)
        }

        onExited: (exitCode, exitStatus) => {
            if (root.fetchRevision !== root.locationRevision) {
                Qt.callLater(() => root.refresh(true))
            } else if (exitCode !== 0) {
                root.lastError = "Weather update failed"
            }
        }
    }

    Process {
        id: geocode
        command: [
            "/usr/bin/curl",
            "--silent", "--show-error", "--fail",
            "--connect-timeout", "8", "--max-time", "15",
            "--get",
            "--data-urlencode", "name=" + root.searchQuery,
            "--data-urlencode", "count=8",
            "--data-urlencode", "language=en",
            "--data-urlencode", "format=json",
            "https://geocoding-api.open-meteo.com/v1/search"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.acceptLocations(text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.searchError = "Location search failed."
        }
    }
}
