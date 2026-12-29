import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Battery + power profile indicator (BAR-11, BAR-4 right cluster). Click opens
// the control center (CC-1; control center panel lands in Phase 7). Battery
// percentage and charging state come from UPower (displayDevice), the active
// profile from power-profiles-daemon through PowerProfiles (SHELL-4).
Item {
    id: root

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

    readonly property string profileKey: {
        if (PowerProfiles.profile === PowerProfile.PowerSaver)
            return "saver"
        if (PowerProfiles.profile === PowerProfile.Performance)
            return "performance"
        return "balanced"
    }

    signal activated()

    implicitWidth: row.implicitWidth + Tokens.gapMedium * 2
    implicitHeight: Tokens.barHeight

    function batteryIcon() {
        if (!hasBattery || percentage < 0)
            return "power"
        if (charging && percentage < 100)
            return "battery_charging_full"
        if (percentage < 10)
            return "battery_alert"
        if (percentage < 20)
            return "battery_1_bar"
        if (percentage < 35)
            return "battery_2_bar"
        if (percentage < 50)
            return "battery_3_bar"
        if (percentage < 65)
            return "battery_4_bar"
        if (percentage < 80)
            return "battery_5_bar"
        if (percentage < 95)
            return "battery_6_bar"
        return "battery_full"
    }

    function profileIcon() {
        if (profileKey === "saver")
            return "eco"
        if (profileKey === "performance")
            return "speed"
        return "balance"
    }

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: Tokens.gapSmall
        anchors.bottomMargin: Tokens.gapSmall
        radius: Tokens.radiusSmall
        color: profileMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent"

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            Icon {
                name: root.batteryIcon()
                size: Tokens.iconSize
                color: root.runningOnBattery && root.percentage >= 0 && root.percentage < 20
                    ? Theme.c.colError : Theme.c.colOnLayer0
            }

            Text {
                visible: root.hasBattery && root.percentage >= 0
                text: Math.round(root.percentage) + "%"
                color: Theme.c.colOnLayer0
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            Icon {
                name: root.profileIcon()
                size: Tokens.iconSize
                color: Theme.c.colSubtext
            }

            Text {
                text: root.profileKey
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }

    MouseArea {
        id: profileMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
