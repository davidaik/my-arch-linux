import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Power page of the Settings window (POWER-7…10, IDLE-13, IDLE-14, D-342,
// D-343): power mode, screen and sleep timeouts per power source, lid and power
// button, battery details, charge limit and battery warnings.
//
// The power mode is the live state of power-profiles-daemon. Everything else is
// saved by ShellSettings and applied in the shell by PowerPolicy.qml and
// BatteryAlert.qml, or read by the hypr scripts, so it works with this window
// closed. The charge limit belongs to the system: hypr/scripts/charge-limit.sh.
SettingsPage {
    id: root

    property bool active: false

    readonly property string chargeScript:
        String(Quickshell.env("HOME") || "") + "/.config/hypr/scripts/charge-limit.sh"
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: battery && battery.ready
    readonly property bool hasBattery: batteryReady
        && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    readonly property var healthDevice: UPower.devices.values.find(
        device => device.isLaptopBattery && device.healthSupported) || null

    property var charge: ({ supported: false })
    // Limit being edited; saved after the last press of − or +.
    property int limitDraft: 80

    readonly property var profileOptions: [
        { value: "power-saver", label: Translation.tr("Power saver"), icon: "energy_savings_leaf" },
        { value: "balanced", label: Translation.tr("Balanced"), icon: "airwave" }
    ].concat(PowerProfiles.hasPerformanceProfile
        ? [{ value: "performance", label: Translation.tr("Performance"), icon: "local_fire_department" }] : [])
    readonly property var sourceProfileOptions: [
        { value: "keep", label: Translation.tr("Don't change") }].concat(profileOptions)
    readonly property string currentProfile: {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver: return "power-saver"
        case PowerProfile.Performance: return "performance"
        default: return "balanced"
        }
    }

    signal message(string text, bool isError)

    onActiveChanged: if (active) statusProc.running = true

    function setProfile(name) {
        PowerProfiles.profile = name === "power-saver" ? PowerProfile.PowerSaver
            : name === "performance" ? PowerProfile.Performance : PowerProfile.Balanced
    }

    function timeoutLabel(seconds) {
        if (seconds === 0)
            return Translation.tr("Never")
        if (seconds < 60 || (seconds < 3600 && seconds % 60 !== 0))
            return seconds + " " + Translation.tr("seconds")
        if (seconds === 60)
            return Translation.tr("1 minute")
        if (seconds === 3600)
            return Translation.tr("1 hour")
        return seconds % 3600 === 0 ? seconds / 3600 + " " + Translation.tr("hours")
            : Math.round(seconds / 60) + " " + Translation.tr("minutes")
    }

    // The saved value is offered too when it was set in settings.json.
    function timeoutOptions(current) {
        var values = [60, 120, 180, 300, 600, 900, 1200, 1800, 3600, 7200]
        if (current > 0 && values.indexOf(current) < 0)
            values = values.concat(current).sort((a, b) => a - b)
        return values.concat(0).map(
            seconds => ({ value: String(seconds), label: timeoutLabel(seconds) }))
    }

    function durationText(seconds) {
        const hours = Math.floor(seconds / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        return hours > 0 ? hours + " h " + minutes + " min" : minutes + " min"
    }

    function batteryStateText() {
        const percent = Math.round(battery.percentage * 100) + "%"
        if (battery.state === UPowerDeviceState.FullyCharged)
            return percent + " · " + Translation.tr("Full")
        if (charging)
            return percent + " · " + Translation.tr("Charging")
        return percent + " · " + (UPower.onBattery
            ? Translation.tr("On battery") : Translation.tr("Plugged in, not charging"))
    }

    function saveLimit(value) {
        if (setProc.running)
            return
        setProc.command = ["bash", chargeScript, "set", String(value)]
        setProc.running = true
    }

    Timer {
        id: limitTimer
        interval: 700
        onTriggered: root.saveLimit(root.limitDraft)
    }

    Process {
        id: statusProc
        command: ["bash", root.chargeScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.charge = JSON.parse(text)
                } catch (e) {
                    root.charge = { supported: false }
                }
                if (root.charge.supported && !limitTimer.running)
                    root.limitDraft = Math.max(55, Math.min(95, root.charge.limit))
            }
        }
    }

    Process {
        id: setProc
        onExited: (exitCode) => {
            if (exitCode !== 0)
                root.message(Translation.tr("The charge limit could not be changed"), true)
            statusProc.running = true
        }
    }

    component TimeoutRow: SettingsSelectRow {
        id: timeoutRow
        required property string settingKey

        filterable: false
        options: root.timeoutOptions(ShellSettings[settingKey])
        value: String(ShellSettings[settingKey])
        onSelected: (value) => ShellSettings.setIdleTimeout(timeoutRow.settingKey, value)
    }

    SettingsGroup {
        title: Translation.tr("Power mode")

        SettingsChoiceRow {
            icon: "speed"
            text: Translation.tr("Current mode")
            options: root.profileOptions
            currentValue: root.currentProfile
            onSelected: (value) => root.setProfile(value)
        }
        SettingsSelectRow {
            filterable: false
            icon: "power"
            text: Translation.tr("When plugged in")
            description: Translation.tr("Mode to switch to when the charger is connected")
            options: root.sourceProfileOptions
            value: ShellSettings.powerProfileAc
            onSelected: (value) => ShellSettings.setPowerProfileFor("powerProfileAc", value)
        }
        SettingsSelectRow {
            filterable: false
            icon: "power_off"
            text: Translation.tr("On battery")
            description: Translation.tr("Mode to switch to when the charger is disconnected")
            relevant: root.hasBattery
            options: root.sourceProfileOptions
            value: ShellSettings.powerProfileBattery
            onSelected: (value) => ShellSettings.setPowerProfileFor("powerProfileBattery", value)
        }
        SettingsSwitchRow {
            icon: "battery_saver"
            text: Translation.tr("Power saver at low battery")
            description: Translation.tr("The earlier mode returns when you plug in")
            relevant: root.hasBattery
            checked: ShellSettings.powerSaverOnLow
            onToggled: (value) => ShellSettings.setPowerSaverOnLow(value)
        }
        SettingsNumberRow {
            icon: "battery_2_bar"
            text: Translation.tr("Turn on Power saver at")
            relevant: root.hasBattery
            available: ShellSettings.powerSaverOnLow
            value: ShellSettings.powerSaverThreshold
            from: 5
            to: 95
            stepSize: 5
            unit: "%"
            onEdited: (value) => ShellSettings.setPowerSaverThreshold(value)
        }
    }

    SettingsGroup {
        title: Translation.tr("Screen and sleep when plugged in")

        TimeoutRow {
            settingKey: "idleScreenOffAc"
            icon: "desktop_access_disabled"
            text: Translation.tr("Turn off screen after")
        }
        TimeoutRow {
            settingKey: "idleLockAc"
            icon: "lock"
            text: Translation.tr("Lock after")
        }
        TimeoutRow {
            settingKey: "idleSuspendAc"
            icon: "bedtime"
            text: Translation.tr("Suspend after")
        }
    }

    SettingsGroup {
        title: Translation.tr("Screen and sleep on battery")
        available: root.hasBattery
        unavailableText: Translation.tr("No battery found")

        TimeoutRow {
            settingKey: "idleScreenOffBattery"
            icon: "desktop_access_disabled"
            text: Translation.tr("Turn off screen after")
        }
        TimeoutRow {
            settingKey: "idleLockBattery"
            icon: "lock"
            text: Translation.tr("Lock after")
        }
        TimeoutRow {
            settingKey: "idleSuspendBattery"
            icon: "bedtime"
            text: Translation.tr("Suspend after")
        }
    }

    SettingsGroup {
        title: Translation.tr("Keep awake, lid and power button")

        SettingsSwitchRow {
            icon: "coffee"
            text: Translation.tr("Keep awake")
            description: Translation.tr("Ignores the timeouts above until you turn it off")
            checked: ShellState.idleInhibited
            onToggled: (value) => ShellState.setIdleInhibited(value)
        }
        SettingsSelectRow {
            filterable: false
            icon: "laptop_windows"
            text: Translation.tr("When the lid is closed")
            description: Translation.tr("With an external display connected, the laptop always stays awake")
            options: [
                { value: "suspend", label: Translation.tr("Suspend") },
                { value: "lock", label: Translation.tr("Lock and turn off screen") },
                { value: "screenOff", label: Translation.tr("Turn off screen") },
                { value: "nothing", label: Translation.tr("Do nothing") }
            ]
            value: ShellSettings.lidCloseAction
            onSelected: (value) => ShellSettings.setLidCloseAction(value)
        }
        SettingsSelectRow {
            filterable: false
            icon: "power_settings_new"
            text: Translation.tr("When the power button is pressed")
            options: [
                { value: "suspend", label: Translation.tr("Suspend") },
                { value: "lock", label: Translation.tr("Lock") },
                { value: "session", label: Translation.tr("Show the session menu") },
                { value: "poweroff", label: Translation.tr("Power off") },
                { value: "nothing", label: Translation.tr("Do nothing") }
            ]
            value: ShellSettings.powerButtonAction
            onSelected: (value) => ShellSettings.setPowerButtonAction(value)
        }
    }

    SettingsGroup {
        title: Translation.tr("Battery")
        available: root.hasBattery
        unavailableText: Translation.tr("No battery found")

        SettingsInfoRow {
            icon: "battery_android_full"
            text: Translation.tr("Level")
            value: root.hasBattery ? root.batteryStateText() : ""
        }
        SettingsInfoRow {
            readonly property real seconds: !root.hasBattery ? 0
                : root.charging ? root.battery.timeToFull : root.battery.timeToEmpty
            icon: "schedule"
            text: root.charging ? Translation.tr("Time until full") : Translation.tr("Time left")
            relevant: seconds > 0
            value: root.durationText(seconds)
        }
        SettingsInfoRow {
            readonly property real watts: root.hasBattery ? Math.abs(root.battery.changeRate) : 0
            icon: "bolt"
            text: root.charging ? Translation.tr("Charging with") : Translation.tr("Power use")
            relevant: watts >= 0.1 && (root.charging || UPower.onBattery)
            value: watts.toFixed(1) + " W"
        }
        SettingsInfoRow {
            icon: "heart_check"
            text: Translation.tr("Health")
            description: Translation.tr("What the battery can still hold compared to when it was new")
            relevant: root.healthDevice !== null
            value: root.healthDevice ? Math.round(root.healthDevice.healthPercentage) + "%" : ""
        }
        SettingsSwitchRow {
            icon: "battery_android_shield"
            text: Translation.tr("Limit charging")
            description: root.charge.installed === false
                ? Translation.tr("Run common/scripts/power.sh once to set this up")
                : Translation.tr("Slows down battery ageing")
            relevant: root.charge.supported === true
            available: root.charge.installed === true
            checked: root.charge.enabled === true
            onToggled: (value) => root.saveLimit(value ? root.limitDraft : "off")
        }
        SettingsNumberRow {
            icon: "battery_android_5"
            text: Translation.tr("Charge up to")
            description: root.charge.start > 0
                ? Translation.tr("Charging starts again below") + " " + root.charge.start + "%" : ""
            relevant: root.charge.supported === true
            available: root.charge.installed === true && root.charge.enabled === true
            value: root.limitDraft
            from: 55
            to: 95
            stepSize: 5
            unit: "%"
            onEdited: (value) => {
                root.limitDraft = value
                limitTimer.restart()
            }
        }
    }

    SettingsGroup {
        title: Translation.tr("Battery warnings")
        available: root.hasBattery
        unavailableText: Translation.tr("No battery found")

        SettingsNumberRow {
            icon: "battery_2_bar"
            text: Translation.tr("Low warning")
            value: ShellSettings.batteryLowThreshold
            from: 0
            to: 100
            stepSize: 5
            unit: "%"
            onEdited: (value) => ShellSettings.setBatteryLowThreshold(value)
        }
        SettingsNumberRow {
            icon: "battery_alert"
            text: Translation.tr("Critical warning")
            value: ShellSettings.batteryCriticalThreshold
            from: 0
            to: 100
            stepSize: 5
            unit: "%"
            onEdited: (value) => ShellSettings.setBatteryCriticalThreshold(value)
        }
        SettingsSwitchRow {
            icon: "bedtime"
            text: Translation.tr("Automatic suspend")
            description: Translation.tr("Suspends the system when battery is low")
            checked: ShellSettings.batteryAutomaticSuspend
            onToggled: (value) => ShellSettings.setBatteryAutomaticSuspend(value)
        }
        SettingsNumberRow {
            icon: "battery_0_bar"
            text: Translation.tr("Suspend at")
            available: ShellSettings.batteryAutomaticSuspend
            value: ShellSettings.batterySuspendThreshold
            from: 0
            to: 100
            stepSize: 5
            unit: "%"
            onEdited: (value) => ShellSettings.setBatterySuspendThreshold(value)
        }
        SettingsNumberRow {
            icon: "battery_full"
            text: Translation.tr("Full warning")
            description: Translation.tr("101% turns it off")
            value: ShellSettings.batteryFullThreshold
            from: 0
            to: 101
            stepSize: 5
            unit: "%"
            onEdited: (value) => ShellSettings.setBatteryFullThreshold(value)
        }
        SettingsSwitchRow {
            icon: "notification_sound"
            text: Translation.tr("Sounds")
            description: Translation.tr("For battery warnings and plugging or unplugging the charger")
            checked: ShellSettings.batterySounds
            onToggled: (value) => ShellSettings.setBatterySounds(value)
        }
    }
}
