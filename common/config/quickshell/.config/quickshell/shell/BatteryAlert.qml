import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Low-battery warning (POWER-6, D-80, Phase 9, D-160), plus the General-tab
// parity options (SETTINGS-2, D-196 — dots-hyprland Battery.qml): a full
// charge warning (batteryFullThreshold, 101 = off), automatic suspend at the
// configured level (batteryAutomaticSuspend/batterySuspendThreshold) and the
// battery sound toggle (batterySounds, dots sounds.battery) for low, critical,
// full and charger plug/unplug events.
//
// Watches UPower.displayDevice while the laptop is discharging and shows a
// shell notification once at the low threshold and again at the critical
// threshold, warning to connect the charger. All thresholds are configurable
// in one place: ~/.config/quickshell-state/settings.json (ShellSettings;
// low/critical defaults 15 % / 7 % — D-160). Connecting the charger (or rising
// above the low threshold) re-arms the warning. Notifications go through
// notify-send so the shell's own NotificationServer records them in history
// and follows DND/fullscreen (NOTIF-1…6).
Item {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery
        && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    // UPowerDevice.percentage is a fraction (0…1) — scale to 0…100 (D-145).
    readonly property real percentage: hasBattery && battery.ready
        ? battery.percentage * 100 : -1
    readonly property bool charging: hasBattery
        && (battery.state === UPowerDeviceState.Charging
            || battery.state === UPowerDeviceState.FullyCharged
            || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool discharging: hasBattery
        && (battery.state === UPowerDeviceState.Discharging
            || battery.state === UPowerDeviceState.PendingDischarge
            || UPower.onBattery)
    readonly property int lowThreshold: Math.round(ShellSettings.batteryLowThreshold)
    readonly property int criticalThreshold: Math.round(ShellSettings.batteryCriticalThreshold)
    readonly property int fullThreshold: Math.round(ShellSettings.batteryFullThreshold)
    readonly property int suspendThreshold: Math.round(ShellSettings.batterySuspendThreshold)
    readonly property bool soundEnabled: ShellSettings.batterySounds
    readonly property bool automaticSuspend: ShellSettings.batteryAutomaticSuspend

    // "" (armed) | "low" | "critical" — one warning per level until re-armed.
    property string warnedLevel: ""
    property bool warnedFull: false
    property bool suspendFired: false

    function pct() {
        var p = Math.round(percentage)
        return p < 0 ? 0 : p
    }

    function playSound(name) {
        if (!soundEnabled)
            return
        soundProc.command = ["sh", "-c",
            "f=/usr/share/sounds/freedesktop/stereo/" + name + ".oga; "
            + "[ -f \"$f\" ] && exec pw-play \"$f\" 2>/dev/null || true"]
        soundProc.running = true
    }

    function sendWarning(level) {
        var critical = level === "critical"
        var title = critical ? "Battery critical" : "Low battery"
        var body = pct() + "% remaining — connect the charger"
        if (critical)
            body = pct() + "% remaining — connect the charger now"
        notifyProc.command = ["notify-send", "-a", "Power", "-u",
            critical ? "critical" : "normal", "-i",
            critical ? "battery_alert" : "battery_20", "-h",
            "string:x-canonical-private-synchronous:battery-warning", title, body]
        notifyProc.running = true
        playSound(critical ? "suspend-error" : "dialog-warning")
    }

    function sendFullWarning() {
        notifyProc.command = ["notify-send", "-a", "Power", "-u", "normal",
            "-i", "battery_full", "-h",
            "string:x-canonical-private-synchronous:battery-warning",
            "Battery full", "Please unplug the charger"]
        notifyProc.running = true
        playSound("complete")
    }

    function checkFull() {
        if (!hasBattery || !battery.ready || percentage < 0)
            return
        var p = pct()
        if (charging && fullThreshold <= 100 && p >= fullThreshold) {
            if (!warnedFull) {
                warnedFull = true
                sendFullWarning()
            }
        } else {
            warnedFull = false
        }
    }

    function checkSuspend() {
        if (!hasBattery || !battery.ready || percentage < 0)
            return
        var p = pct()
        if (!charging && discharging && automaticSuspend && p <= suspendThreshold) {
            if (!suspendFired) {
                suspendFired = true
                suspendProc.running = true
            }
        } else if (charging || p > suspendThreshold) {
            suspendFired = false
        }
    }

    // Reset the warning state and take the warning notification(s) away
    // (POWER-6 acceptance: connecting the charger stops the warning).
    // The critical notification is sent with critical urgency, and critical
    // popups stay until dismissed (NOTIF-2), so resetting the state alone left
    // the "Battery critical" popup and its history entry on screen after the
    // charger was connected (D-167). Dismiss every notification from the
    // "Power" app (the app name used by sendWarning below).
    function clearWarning() {
        if (warnedLevel === "")
            return
        warnedLevel = ""
        ShellState.dismissAppNotifications("Power")
    }

    function check() {
        if (!hasBattery || !battery.ready || percentage < 0)
            return
        // Charging (or on AC) stops the warning and re-arms it for the next
        // discharge (POWER-6 acceptance).
        if (charging || !discharging) {
            clearWarning()
            return
        }
        // Compare the percentage the user sees (rounded, as in the bar/CC) so
        // "threshold = 98 %" fires when the battery reads 98 %, not only after
        // the unrounded UPower fraction drops below it (D-165).
        var p = pct()
        if (p > lowThreshold) {
            clearWarning()
            return
        }
        // Critical is checked first: jumping straight below critical still
        // warns (at critical) without a duplicate low warning.
        if (p <= criticalThreshold) {
            if (warnedLevel !== "critical") {
                warnedLevel = "critical"
                sendWarning("critical")
            }
            return
        }
        if (warnedLevel === "") {
            warnedLevel = "low"
            sendWarning("low")
        }
    }

    onPercentageChanged: {
        check()
        checkFull()
        checkSuspend()
    }
    onChargingChanged: {
        check()
        checkFull()
        checkSuspend()
        if (hasBattery && battery.ready && soundEnabled)
            playSound(charging ? "power-plug" : "power-unplug")
    }
    onDischargingChanged: {
        check()
        checkFull()
        checkSuspend()
    }
    onLowThresholdChanged: check()
    onCriticalThresholdChanged: check()
    onFullThresholdChanged: checkFull()
    onSuspendThresholdChanged: checkSuspend()
    onAutomaticSuspendChanged: checkSuspend()
    Component.onCompleted: {
        check()
        checkFull()
        checkSuspend()
    }

    Process {
        id: notifyProc
    }
    Process {
        id: soundProc
    }
    Process {
        id: suspendProc
        command: ["sh", "-c", "systemctl suspend || loginctl suspend"]
    }
}
