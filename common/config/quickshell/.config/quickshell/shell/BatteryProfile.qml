import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Battery indicator (BAR-11, D-170 — dots-hyprland BatteryIndicator): a 30 x
// 18 px rounded progress bar in colOnSecondaryContainer (m3error when low and
// not charging) with the percentage cut out of the bar in 13 px, plus a bolt
// icon while charging. Battery percentage and charging state come from UPower
// (displayDevice); the active PPD profile is shown by the util-buttons profile
// toggle. Hovering the indicator opens the dots BatteryPopup tooltip
// (BatteryTooltip.qml — time to empty/full, charge rate, health; POWER-4,
// D-178); clicking the bar's right group opens the control center (CC-1).
Item {
    id: root

    // Bar screen, passed by Bar.qml so the tooltip opens on this monitor.
    property var screen: null

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    // UPowerDevice.percentage is a fraction (energy / energyCapacity, 0…1),
    // not 0…100 — scale it here so the thresholds below and the "%" text are
    // right (a full battery showed "1%"; D-145).
    readonly property real percentage: battery && battery.ready ? battery.percentage * 100 : -1
    readonly property bool charging: battery
        && (battery.state === UPowerDeviceState.Charging
            || battery.state === UPowerDeviceState.FullyCharged
            || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool runningOnBattery: UPower.onBattery
    readonly property bool isLow: percentage >= 0
        && percentage <= ShellSettings.batteryLowThreshold
    readonly property string percentageText: percentage >= 0
        ? String(Math.round(percentage)) : "--"
    readonly property color highlightColor: isLow && !charging
        ? Theme.c.colError : Theme.c.colOnSecondaryContainer
    readonly property color trackColor: Tokens.withAlpha(highlightColor, 0.5)

    visible: hasBattery && percentage >= 0
    implicitWidth: batteryBar.implicitWidth
    implicitHeight: Tokens.barHeight

    Rectangle {
        id: batteryBar
        anchors.centerIn: parent
        implicitWidth: Tokens.barBatteryWidth
        implicitHeight: Tokens.barBatteryHeight
        width: implicitWidth
        height: implicitHeight
        radius: Tokens.radiusFull
        color: root.trackColor

        Rectangle {
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
            }
            width: parent.width * Math.max(0, Math.min(1, root.percentage / 100))
            height: parent.height
            radius: Tokens.radiusFull
            color: root.highlightColor
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 0

            Icon {
                visible: root.charging && root.percentage < 100
                name: "bolt"
                size: Tokens.fontSizeSmaller
                fill: 1
                color: Theme.c.colLayer1Base
                Layout.leftMargin: -Tokens.gapTiny
                Layout.rightMargin: -Tokens.gapTiny
            }

            Text {
                text: root.percentageText
                color: Theme.c.colLayer1Base
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.barBatteryFontSize)
                font.weight: text.length > 2 ? Font.Medium : Font.DemiBold
                textFormat: Text.PlainText
            }
        }
    }

    // Hover-only surface by default (acceptedButtons: Qt.NoButton keeps the
    // right-group click on the parent MouseArea). When "Tooltips: Click to
    // show" is on (SETTINGS-2, D-197 — dots bar.tooltips.clickToShow) hovering
    // is disabled and a click toggles the tooltip instead. Reports the
    // indicator centre in window (screen) coordinates to the BatteryTooltip
    // overlay (D-178).
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: !ShellSettings.barTooltipsClickToShow
        acceptedButtons: ShellSettings.barTooltipsClickToShow
            ? Qt.LeftButton : Qt.NoButton

        function toggleTooltip() {
            if (ShellState.batteryTooltipOpen) {
                ShellState.hideBatteryTooltip()
            } else {
                ShellState.showBatteryTooltip(
                    root.mapToItem(null, root.width / 2, 0).x, root.screen)
            }
        }

        onContainsMouseChanged: {
            if (ShellSettings.barTooltipsClickToShow)
                return
            if (containsMouse)
                ShellState.showBatteryTooltip(
                    root.mapToItem(null, root.width / 2, 0).x, root.screen)
            else
                ShellState.hideBatteryTooltip()
        }
        onClicked: toggleTooltip()
    }
}
