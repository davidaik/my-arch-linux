pragma Singleton

// Weather — wttr.in weather service (SETTINGS-2, D-201; dots Weather.qml).
//
// Fetches the current conditions for the configured city (or GPS location via
// QtPositioning when weatherEnableGPS is on and a location backend works) and
// exposes the normalised `data` object the background Weather widget reads
// (temp, wCode, humidity, wind, ...). The Settings Background → Widget:
// Weather section controls city / US units / fetch interval / GPS.
//
// The service only fetches while the weather widget is enabled
// (ShellSettings.bgWeatherEnable); curl and jq are runtime dependencies
// (common/dependencies/shell.txt).

import QtQuick
import Quickshell
import Quickshell.Io
import QtPositioning
import "shared"

Singleton {
    id: root

    readonly property bool needed: ShellSettings.bgWeatherEnable
    readonly property int fetchInterval: Math.max(5, ShellSettings.weatherFetchInterval) * 60 * 1000
    readonly property string city: ShellSettings.weatherCity
    readonly property bool useUSCS: ShellSettings.weatherUseUSCS
    property bool gpsActive: ShellSettings.weatherEnableGPS

    property var location: ({
        valid: false,
        lat: 0,
        lon: 0
    })

    property var data: ({
        uv: 0,
        humidity: "",
        sunrise: "",
        sunset: "",
        windDir: "N",
        wCode: "113",
        city: "",
        wind: "",
        precip: "",
        visib: "",
        press: "",
        temp: "--",
        tempFeelsLike: "",
        lastRefresh: "",
        valid: false
    })

    function refineData(parsed) {
        var cur = (parsed && parsed.current) || ({})
        var astro = (parsed && parsed.astronomy) || ({})
        var loc = (parsed && parsed.location) || ({})
        var temp = {}
        temp.uv = cur.uvIndex !== undefined ? cur.uvIndex : 0
        temp.humidity = (cur.humidity || 0) + "%"
        temp.sunrise = astro.sunrise || ""
        temp.sunset = astro.sunset || ""
        temp.windDir = cur.winddir16Point || "N"
        temp.wCode = String(cur.weatherCode || "113")
        temp.city = (loc.areaName && loc.areaName[0] && loc.areaName[0].value) || ""
        if (root.useUSCS) {
            temp.wind = (cur.windspeedMiles || 0) + " mph"
            temp.precip = (cur.precipInches || 0) + " in"
            temp.visib = (cur.visibilityMiles || 0) + " mi"
            temp.press = (cur.pressureInches || 0) + " inHg"
            temp.temp = (cur.temp_F || 0) + "°F"
            temp.tempFeelsLike = (cur.FeelsLikeF || 0) + "°F"
        } else {
            temp.wind = (cur.windspeedKmph || 0) + " km/h"
            temp.precip = (cur.precipMM || 0) + " mm"
            temp.visib = (cur.visibility || 0) + " km"
            temp.press = (cur.pressure || 0) + " hPa"
            temp.temp = (cur.temp_C || 0) + "°C"
            temp.tempFeelsLike = (cur.FeelsLikeC || 0) + "°C"
        }
        temp.lastRefresh = Qt.formatDateTime(new Date(), "HH:mm • dd/MM")
        temp.valid = true
        root.data = temp
    }

    function formatCityName(name) {
        return encodeURIComponent(String(name || "").trim()).replace(/%20/g, "+")
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function getData() {
        if (!root.needed)
            return
        if (fetcher.running)
            return
        var loc = (root.gpsActive && root.location.valid)
            ? root.location.lat + "," + root.location.lon
            : root.formatCityName(root.city)
        // Settings → Services → Networking user agent (dots networking.userAgent,
        // D-212).
        var ua = String(ShellSettings.networkingUserAgent || "").trim()
        var command = "curl -s --max-time 15 "
            + (ua !== "" ? "-A " + root.shellQuote(ua) + " " : "")
            + "\"wttr.in/" + loc + "?format=j1\" | "
            + "jq '{current: .current_condition[0], location: .nearest_area[0], "
            + "astronomy: .weather[0].astronomy[0]}'"
        fetcher.command = ["bash", "-c", command]
        fetcher.running = true
    }

    onNeededChanged: {
        if (needed)
            getData()
    }
    onCityChanged: if (needed) getData()
    onUseUSCSChanged: if (needed) getData()
    onGpsActiveChanged: if (needed && !gpsActive) getData()

    Component.onCompleted: {
        if (needed && gpsActive)
            positionSource.start()
        if (needed && !gpsActive)
            getData()
    }

    Process {
        id: fetcher
        command: ["bash", "-c", "true"]
        stdout: StdioCollector {
            id: weatherOutput
            onStreamFinished: {
                var text = String(weatherOutput.text || "").trim()
                if (text.length === 0)
                    return
                try {
                    root.refineData(JSON.parse(text))
                } catch (e) {
                    console.warn("[Weather] parse failed: " + e.message)
                }
            }
        }
    }

    PositionSource {
        id: positionSource
        updateInterval: root.fetchInterval
        active: root.needed && root.gpsActive

        onPositionChanged: {
            if (position.latitudeValid && position.longitudeValid) {
                root.location = {
                    valid: true,
                    lat: position.coordinate.latitude,
                    lon: position.coordinate.longitude
                }
                root.getData()
            } else {
                root.gpsActive = root.location.valid
                console.warn("[Weather] failed to get the GPS location")
            }
        }

        onValidityChanged: {
            if (!positionSource.valid && root.gpsActive) {
                positionSource.stop()
                root.location = { valid: false, lat: 0, lon: 0 }
                root.gpsActive = false
                if (root.needed) {
                    Quickshell.execDetached(["notify-send", "Weather Service",
                        "Cannot find a GPS service. Using the fallback city instead.",
                        "-a", "Shell"])
                    root.getData()
                }
            }
        }
    }

    Timer {
        running: root.needed && !root.gpsActive
        repeat: true
        interval: root.fetchInterval
        triggeredOnStart: true
        onTriggered: root.getData()
    }
}
