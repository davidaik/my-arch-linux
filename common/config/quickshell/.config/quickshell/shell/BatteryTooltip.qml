import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "shared/Tokens.js" as Tokens

// Battery tooltip (BAR-11, POWER-4, D-178, D-344), shown while the bar's battery
// indicator (BatteryProfile) is hovered.
BarTooltip {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery
        && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    readonly property int chargeState: hasBattery ? battery.state
        : UPowerDeviceState.Unknown
    readonly property bool isCharging: chargeState === UPowerDeviceState.Charging
    readonly property bool isFullyCharged: chargeState
        === UPowerDeviceState.FullyCharged
    // Dots Battery.energyRate/changeRate (W) and timeToEmpty/timeToFull (s).
    readonly property real power: hasBattery && battery.ready
        ? Math.abs(battery.changeRate) : 0
    readonly property real timeValue: hasBattery && battery.ready
        ? (isCharging ? battery.timeToFull : battery.timeToEmpty) : 0
    readonly property bool showTime: hasBattery && battery.ready
        && !(isFullyCharged || timeValue <= 0 || power <= 0.01)
    readonly property bool showPower: hasBattery && battery.ready
        && !isFullyCharged && power > 0
    // Dots Battery.health: the first laptop battery that supports health;
    // healthPercentage may be a 0…1 fraction or already a percentage.
    readonly property real health: {
        if (!hasBattery)
            return 0
        const devices = UPower.devices.values
        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i]
            if (dev.isLaptopBattery && dev.healthSupported) {
                const h = dev.healthPercentage
                if (h === 0)
                    return 0.01
                if (h < 1)
                    return h * 100
                return h
            }
        }
        return 0
    }

    readonly property bool showHealth: health > 0

    function formatTime(seconds) {
        const h = Math.floor(seconds / 3600)
        const m = Math.floor((seconds % 3600) / 60)
        if (h > 0)
            return h + "h, " + m + "m"
        return m + "m"
    }

    function stateText() {
        if (isFullyCharged)
            return "Fully charged"
        if (isCharging)
            return "Charging"
        return UPower.onBattery ? "On battery" : "Plugged in, not charging"
    }

    open: ShellState.batteryTooltipOpen && hasBattery
    tooltipScreen: ShellState.batteryTooltipScreen
    anchorX: ShellState.batteryTooltipAnchorX
    anchorY: ShellState.batteryTooltipAnchorY
    currentPage: page

    BarTooltipPage {
        id: page
        icon: root.isCharging ? "bolt" : "battery_android_full"
        title: "Battery"
        subtitle: root.stateText()
        highlighted: root.isCharging

        // Joined rows; the group is hidden when there is nothing to show.
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showTime || root.showPower || root.showHealth
            spacing: Tokens.settingsGroupGap

            BarTooltipRow {
                visible: root.showTime
                first: true
                last: !root.showPower && !root.showHealth
                rowIcon: "schedule"
                rowLabel: root.isCharging ? "Time to full" : "Time to empty"
                rowValue: root.formatTime(root.timeValue)
            }
            BarTooltipRow {
                visible: root.showPower
                first: !root.showTime
                last: !root.showHealth
                rowIcon: "bolt"
                rowLabel: root.isCharging ? "Charging" : "Discharging"
                rowValue: root.power.toFixed(2) + " W"
            }
            BarTooltipRow {
                visible: root.showHealth
                first: !root.showTime && !root.showPower
                last: true
                rowIcon: "heart_check"
                rowLabel: "Health"
                rowValue: root.health.toFixed(1) + "%"
            }
        }
    }
}
