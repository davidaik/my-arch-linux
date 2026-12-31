pragma Singleton

// Anti-flashbang service — dots-hyprland `HyprlandAntiFlashbangShader` and the
// brightness-adjustment half of dots `Brightness` (D-227, CC-2).
//
// Content adjustment installs one of the bundled Hyprland screen shaders
// (`~/.config/hypr/shaders/anti-flashbang{,-weak}.glsl`, stowed from the repo)
// through `decoration:screen_shader` and enables monitor-only damage tracking.
// The brightness adjustment dims the display after content switches by
// sampling the active screen's mean lightness (grim + magick) and applying the
// dots exponential curve: 6.600135 + 216.360356 * e^(-0.0811129189 * x),
// where x is the mean grey lightness in percent.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string shaderPath: home
        + "/.config/hypr/shaders/anti-flashbang.glsl"
    readonly property string weakShaderPath: home
        + "/.config/hypr/shaders/anti-flashbang-weak.glsl"
    readonly property bool brightnessAdjust: ShellSettings.antiFlashbangBrightness

    // Content adjustment (shader) state
    property bool enabled: false
    property bool weak: false
    property bool stateKnown: false

    // Brightness adjustment state
    property real baseBrightness: 1.0
    property real multiplier: 1.0
    property bool baseKnown: false
    property string activeScreen: ""
    property bool pendingShot: false

    onBrightnessAdjustChanged: {
        if (root.brightnessAdjust) {
            root.readBaseBrightness()
            root.applyBrightness()
        } else {
            root.multiplier = 1.0
            if (root.baseKnown)
                root.setHardwareBrightness(root.baseBrightness)
        }
    }

    function shaderLua(path) {
        return "{ decoration = { screen_shader = \"" + path + "\" }, "
            + "debug = { damage_tracking = 1 } }"
    }

    function enable() {
        root.enabled = true
        root.weak = false
        Quickshell.execDetached(["hyprctl", "eval", "hl.config("
            + root.shaderLua(root.shaderPath) + ")"])
    }

    function enableWeak() {
        root.enabled = true
        root.weak = true
        Quickshell.execDetached(["hyprctl", "eval", "hl.config("
            + root.shaderLua(root.weakShaderPath) + ")"])
    }

    function disable() {
        root.enabled = false
        root.weak = false
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.config({ decoration = { screen_shader = \"\" } })"])
    }

    function toggle() {
        if (root.enabled)
            root.disable()
        else
            root.enable()
    }

    function cycle() {
        if (!root.enabled)
            root.enableWeak()
        else if (root.weak)
            root.enable()
        else
            root.disable()
    }

    function refresh() {
        if (!getProc.running)
            getProc.running = true
    }

    Process {
        id: getProc
        command: ["hyprctl", "getoption", "decoration:screen_shader"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = String(this.text || "")
                root.stateKnown = true
                root.weak = text.indexOf(root.weakShaderPath) >= 0
                root.enabled = root.weak
                    || text.indexOf(root.shaderPath) >= 0
            }
        }
    }

    // --- Brightness adjustment (dots Brightness.qml) -------------------------

    function multiplierForLightness(x) {
        return (6.600135 + 216.360356 * Math.pow(Math.E, -0.0811129189 * x)) / 100.0
    }

    function readBaseBrightness() {
        if (!readProc.running)
            readProc.running = true
    }

    // Called by the shell's brightness controls so the dimming never
    // compounds: the user's chosen level is the base.
    function setBaseBrightness(value) {
        const v = Math.max(0, Math.min(1, value))
        root.baseBrightness = v
        root.baseKnown = true
        root.applyBrightness()
    }

    function applyBrightness() {
        if (!root.baseKnown)
            return
        const level = Math.max(1, Math.round(root.baseBrightness
            * (root.brightnessAdjust ? root.multiplier : 1) * 100))
        root.setHardwareBrightness(level / 100)
    }

    function setHardwareBrightness(fraction) {
        const pct = Math.max(1, Math.round(fraction * 100))
        Quickshell.execDetached(["bash", "-c",
            "brightnessctl set " + pct + "% --quiet 2>/dev/null"])
    }

    function takeScreenshot() {
        if (screenshotProc.running)
            return
        const screen = ShellState.activeScreen ? String(ShellState.activeScreen.name) : ""
        if (screen === "")
            return
        screenshotProc.command = ["bash", "-c", "grim -o '" + screen
            + "' - | magick png:- -colorspace Gray -format \"%[fx:mean*100]\" info:"]
        screenshotProc.running = true
    }

    Process {
        id: readProc
        command: ["bash", "-c", "brightnessctl g 2>/dev/null; brightnessctl m 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const vals = String(this.text || "").trim().split(/\s+/)
                if (vals.length < 2)
                    return
                const cur = parseFloat(vals[0])
                const max = parseFloat(vals[1])
                if (isNaN(cur) || !(max > 0))
                    return
                root.baseBrightness = Math.max(0, Math.min(1, cur / max))
                root.baseKnown = true
                root.applyBrightness()
            }
        }
    }

    Process {
        id: screenshotProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const lightness = parseFloat(String(this.text || "").trim())
                if (isNaN(lightness))
                    return
                root.multiplier = Math.max(0.2,
                    Math.min(1, root.multiplierForLightness(lightness)))
                root.applyBrightness()
            }
        }
    }

    Connections {
        target: Hyprland
        enabled: root.brightnessAdjust && Theme.isDark
        function onRawEvent(event) {
            if (event.name === "workspacev2")
                contentTimer.restart()
            else if (event.name === "activewindowv2"
                || event.name === "windowtitlev2")
                contentTimer.restart()
        }
    }

    Timer {
        id: contentTimer
        interval: 300
        repeat: false
        onTriggered: if (root.brightnessAdjust) root.takeScreenshot()
    }

    Component.onCompleted: {
        refresh()
        if (root.brightnessAdjust)
            readBaseBrightness()
    }
}
