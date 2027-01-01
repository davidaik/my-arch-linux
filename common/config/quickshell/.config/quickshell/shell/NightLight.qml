pragma Singleton

// Night Light service — dots-hyprland `Hyprsunset` (D-227, CC-2).
//
// Controls the hyprsunset temperature (warm colour temperature for night
// light) and the automatic schedule (from/to, ShellSettings.nightLight*).
// hyprsunset is started on demand and the identity temperature 6000 K means
// "off" (same as dots). The gamma half of the dots eye-protection feature is
// the control center brightness slider's lower 30 % (D-175) and the eye
// protection dialog's Gamma slider (ControlCenter.qml).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int defaultColorTemperature: 6000

    // State
    property bool temperatureActive: false
    property bool stateFetched: false

    // Settings (dots Config.options.light.night.*)
    readonly property bool automatic: ShellSettings.nightLightAutomatic
    readonly property int colorTemperature: ShellSettings.nightLightColorTemperature
    readonly property string from: ShellSettings.nightLightFrom
    readonly property string to: ShellSettings.nightLightTo

    // Manual override (dots manualActive): the schedule is ignored until the
    // scheduled on/off state flips again.
    property bool manualSet: false
    property bool manualScheduleState: false
    property int minuteTick: 0

    onMinuteTickChanged: root.reEvaluate()
    onAutomaticChanged: {
        root.manualSet = false
        root.reEvaluate()
    }
    onColorTemperatureChanged: {
        if (!root.temperatureActive)
            return
        Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature",
            String(root.colorTemperature)])
    }

    // Re-evaluate the schedule every second; the derived minute change drives
    // reEvaluate so changes at :00 hit within a second.
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.minuteTick = Math.floor(Date.now() / 60000)
    }

    function parseMinutes(text) {
        const parts = String(text || "").split(":")
        const h = Number(parts[0])
        const m = Number(parts[1])
        if (!isFinite(h) || !isFinite(m))
            return 0
        return Math.max(0, Math.min(24 * 60 - 1, h * 60 + m))
    }

    function inBetween(t, from, to) {
        if (from < to)
            return t >= from && t <= to
        return t >= from || t <= to
    }

    function scheduledOn() {
        const now = new Date()
        const t = now.getHours() * 60 + now.getMinutes()
        return root.inBetween(t, root.parseMinutes(root.from),
            root.parseMinutes(root.to))
    }

    function reEvaluate() {
        if (root.manualSet) {
            // Release the manual override once the schedule flips (dots).
            if (root.automatic
                && root.scheduledOn() !== root.manualScheduleState)
                root.manualSet = false
            else
                return
        }
        if (!root.automatic)
            return
        const on = root.scheduledOn()
        if (on) {
            if (!root.temperatureActive)
                root.enableTemperature()
        } else if (root.temperatureActive) {
            root.disableTemperature()
        }
    }

    function startHyprsunset() {
        Quickshell.execDetached(["bash", "-c",
            "pidof hyprsunset >/dev/null 2>&1 || (hyprsunset >/dev/null 2>&1 &)"])
    }

    function enableTemperature() {
        root.temperatureActive = true
        root.startHyprsunset()
        Quickshell.execDetached(["bash", "-c",
            "for i in 1 2 3 4 5 6 7 8 9 10; do hyprctl hyprsunset temperature "
            + root.colorTemperature + " 2>/dev/null && exit 0; sleep 0.1; done; exit 0"])
    }

    function disableTemperature() {
        root.temperatureActive = false
        root.startHyprsunset()
        Quickshell.execDetached(["bash", "-c",
            "for i in 1 2 3 4 5 6 7 8 9 10; do hyprctl hyprsunset temperature "
            + root.defaultColorTemperature + " 2>/dev/null && exit 0; sleep 0.1; done; exit 0"])
    }

    function toggleTemperature(active) {
        const next = active === undefined ? !root.temperatureActive : !!active
        root.manualSet = true
        root.manualScheduleState = root.scheduledOn()
        if (next)
            root.enableTemperature()
        else
            root.disableTemperature()
        // Remembered for the next login (D-307).
        DeviceState.setNightLight(next)
    }

    function fetchState() {
        if (!fetchProc.running)
            fetchProc.running = true
    }

    Process {
        id: fetchProc
        running: true
        command: ["bash", "-c", "hyprctl hyprsunset temperature"]
        stdout: StdioCollector {
            onStreamFinished: {
                const output = String(this.text || "").trim()
                root.stateFetched = true
                // Automatic mode owns the state from the schedule; only sync
                // the daemon state while automatic is off.
                if (root.automatic || root.manualSet)
                    return
                if (output.length === 0 || output.startsWith("Couldn't"))
                    root.temperatureActive = false
                else
                    root.temperatureActive = Number(output)
                        !== root.defaultColorTemperature
            }
        }
    }

    Component.onCompleted: reEvaluate()
}
