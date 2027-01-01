import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Battery tooltip — dots-hyprland BatteryPopup inside StyledPopup (BAR-11,
// POWER-4, D-178).
//
// Shown while the bar's battery indicator (BatteryProfile) is hovered: a
// surfaceContainer card below the bar, centred on the indicator, with the
// dots rows — header "Battery" (battery_android_full), time to empty/full
// (when the device reports one), charge/discharge rate in W (or "Fully
// charged") and battery health. Hover only: it never takes keyboard focus and
// is masked to the card, so it cannot swallow clicks elsewhere on the screen.
PanelWindow {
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
        ? battery.changeRate : 0
    readonly property real timeValue: hasBattery && battery.ready
        ? (isCharging ? battery.timeToFull : battery.timeToEmpty) : 0
    readonly property bool showTime: hasBattery && battery.ready
        && !(isFullyCharged || timeValue <= 0 || power <= 0.01)
    readonly property bool showPower: hasBattery && battery.ready
        && !(!isFullyCharged && power === 0)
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

    function formatTime(seconds) {
        const h = Math.floor(seconds / 3600)
        const m = Math.floor((seconds % 3600) / 60)
        if (h > 0)
            return h + "h, " + m + "m"
        return m + "m"
    }

    function powerLabel() {
        if (isFullyCharged)
            return "Fully charged"
        if (isCharging)
            return "Charging:"
        return "Discharging:"
    }

    screen: ShellState.batteryTooltipScreen
        ? ShellState.batteryTooltipScreen : ShellState.activeScreen
    visible: ShellState.batteryTooltipOpen && hasBattery
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-popup"
    mask: Region {
        item: card
    }

    Rectangle {
        id: card

        x: Math.max(Tokens.gapMedium,
            Math.min(root.width - width - Tokens.gapMedium,
                ShellState.batteryTooltipAnchorX - width / 2))
        y: Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact) + Tokens.gapSmall
        implicitWidth: cardColumn.implicitWidth + Tokens.batteryTooltipPad * 2
        implicitHeight: cardColumn.implicitHeight + Tokens.batteryTooltipPad * 2
        width: implicitWidth
        height: implicitHeight
        radius: Tokens.radiusSmall
        color: Theme.c.colSurfaceContainer
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        ColumnLayout {
            id: cardColumn
            anchors.centerIn: parent
            spacing: Tokens.batteryTooltipGap

            // Dots StyledPopupHeaderRow: battery_android_full + "Battery".
            Row {
                spacing: Tokens.batteryTooltipHeaderGap

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "battery_android_full"
                    size: Tokens.fontSizeLarge
                    color: Theme.c.colOnSurfaceVariant
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Battery"
                    color: Theme.c.colOnSurfaceVariant
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    font.weight: Font.DemiBold
                    textFormat: Text.PlainText
                }
            }

            // Dots StyledPopupValueRow: icon, label, right-aligned value.
            ValueRow {
                visible: root.showTime
                rowIcon: "schedule"
                rowLabel: root.isCharging ? "Time to full:" : "Time to empty:"
                rowValue: root.formatTime(root.timeValue)
            }
            ValueRow {
                visible: root.showPower
                rowIcon: "bolt"
                rowLabel: root.powerLabel()
                rowValue: root.isFullyCharged ? ""
                    : root.power.toFixed(2) + "W"
            }
            ValueRow {
                rowIcon: "heart_check"
                rowLabel: "Health:"
                rowValue: root.health.toFixed(1) + "%"
            }
        }
    }

    component ValueRow: RowLayout {
        id: row

        property string rowIcon: ""
        property string rowLabel: ""
        property string rowValue: ""

        spacing: Tokens.batteryTooltipGap

        Icon {
            Layout.alignment: Qt.AlignVCenter
            name: row.rowIcon
            size: Tokens.fontSizeLarge
            color: Theme.c.colOnSurfaceVariant
        }
        Text {
            Layout.alignment: Qt.AlignVCenter
            text: row.rowLabel
            color: Theme.c.colOnSurfaceVariant
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            textFormat: Text.PlainText
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignRight
            visible: row.rowValue !== ""
            text: row.rowValue
            color: Theme.c.colOnSurfaceVariant
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            textFormat: Text.PlainText
        }
    }
}
