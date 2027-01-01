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
// D-178); clicking the bar's status group opens the control center (CC-1).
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

    visible: hasBattery && percentage >= 0
    implicitWidth: batteryBar.implicitWidth
    implicitHeight: Tokens.barHeight

    // Dots ClippedProgressBar (D-170, D-219): rounded track with the percentage
    // cut out of the bar through an inverted text mask; the bolt sits left of
    // the percentage while charging.
    ClippedProgressBar {
        id: batteryBar
        anchors.centerIn: parent
        value: Math.max(0, Math.min(1, root.percentage / 100))
        highlightColor: root.highlightColor
        text: root.percentageText

        Item {
            anchors.centerIn: parent
            width: batteryBar.valueBarWidth
            height: batteryBar.valueBarHeight

            RowLayout {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: (parent.height - height) / 2
                }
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

                StyledText {
                    text: batteryBar.text
                    color: Theme.c.colLayer1Base
                    font.pixelSize: Theme.fs(Tokens.barBatteryFontSize)
                    font.weight: text.length > 2 ? Font.Medium : Font.DemiBold
                }
            }
        }
    }

    // Hover-only surface: acceptedButtons Qt.NoButton leaves the click to the
    // status group, which opens the control center (D-333). Reports the
    // indicator centre in bar window coordinates to BatteryTooltip, which uses
    // the one along the bar: the bar window spans that screen edge (D-178, D-344).
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        onContainsMouseChanged: {
            if (containsMouse)
                ShellState.showBatteryTooltip(
                    root.mapToItem(null, root.width / 2, root.height / 2), root.screen)
            else
                ShellState.hideBatteryTooltip()
        }
    }
}
