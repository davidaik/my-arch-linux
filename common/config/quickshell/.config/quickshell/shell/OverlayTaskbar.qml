pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Overlay taskbar — top-centre pill (dots OverlayTaskbar): one toggle button per
// available widget (left-click toggles presence in the overlay, right-click
// recenters it), then the clock and the battery.
Rectangle {
    id: root

    property var controller: null
    readonly property bool overlayOpen: root.controller
        ? root.controller.overlayOpen === true : false
    readonly property real padding: Tokens.gapSmall

    readonly property string stateTimeText: Qt.formatDateTime(clock.date,
        ShellSettings.clockFormat)

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: root.battery !== null
        && root.battery !== undefined
        && (root.battery.isLaptopBattery === true
            || root.battery.type === UPowerDeviceType.Battery)
    readonly property real batteryPercentage: {
        if (!root.hasBattery || !root.battery.ready)
            return -1
        var p = Number(root.battery.percentage)
        return isFinite(p) ? p * 100 : -1
    }
    readonly property bool batteryCharging: root.hasBattery
        && (root.battery.state === UPowerDeviceState.Charging
            || root.battery.state === UPowerDeviceState.FullyCharged
            || root.battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool batteryLow: root.batteryPercentage >= 0
        && root.batteryPercentage <= ShellSettings.batteryLowThreshold
        && !root.batteryCharging

    visible: root.overlayOpen
    opacity: root.overlayOpen ? 1 : 0
    implicitWidth: contentRow.implicitWidth + root.padding * 2
    implicitHeight: contentRow.implicitHeight + root.padding * 2
    width: implicitWidth
    height: implicitHeight
    color: Theme.c.colSurfaceContainer
    radius: Tokens.radiusLarge
    border.color: Theme.c.colOutlineVariant
    border.width: Tokens.borderWidth

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationExit)
            easing.type: Easing.OutCubic
        }
    }

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Consume clicks on the pill so they do not reach the canvas and close the
    // overlay.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
    }

    RowLayout {
        id: contentRow
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: Tokens.gapSmall

        Row {
            spacing: Tokens.gapSmall

            Repeater {
                model: root.controller ? root.controller.availableWidgets : []

                delegate: WidgetButton {
                    required property var modelData
                    identifier: modelData.identifier
                    materialSymbol: modelData.materialSymbol
                    controller: root.controller
                }
            }
        }

        Separator {}

        TimeWidget {
            text: root.stateTimeText
        }

        Separator {
            visible: root.hasBattery
        }

        BatteryWidget {
            visible: root.hasBattery
            charging: root.batteryCharging
            percentText: root.batteryPercentage >= 0
                ? Math.round(root.batteryPercentage) + "%" : "--"
            textColor: root.batteryLow ? Theme.c.colError : Theme.c.colOnSurface
        }
    }

    component Separator: Rectangle {
        Layout.fillHeight: true
        Layout.preferredWidth: Tokens.borderWidth
        Layout.topMargin: Tokens.gapSmall
        Layout.bottomMargin: Tokens.gapSmall
        color: Theme.c.colOutlineVariant
    }

    component TimeWidget: Text {
        Layout.alignment: Qt.AlignVCenter
        Layout.leftMargin: Tokens.gapSmall
        Layout.rightMargin: Tokens.gapTiny
        color: Theme.c.colOnSurface
        font.family: Tokens.fontNumbers
        font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    component BatteryWidget: Row {
        id: batteryWidget

        property bool charging: false
        property string percentText: ""
        property color textColor: Theme.c.colOnSurface

        Layout.alignment: Qt.AlignVCenter
        Layout.leftMargin: Tokens.gapTiny
        Layout.rightMargin: Tokens.gapTiny
        spacing: Tokens.gapTiny

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: batteryWidget.charging ? "bolt" : "battery_android_full"
            size: Tokens.iconSizeLarge
            fill: 1
            color: batteryWidget.textColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: batteryWidget.percentText
            color: batteryWidget.textColor
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    component WidgetButton: Item {
        id: widgetButton

        required property string identifier
        required property string materialSymbol
        property var controller: null

        readonly property bool toggled: widgetButton.controller
            ? (widgetButton.controller.openWidgets || []).indexOf(widgetButton.identifier) >= 0
            : false

        implicitWidth: Tokens.iconSizeLarge + Tokens.gapSmall * 2
        implicitHeight: implicitWidth
        width: implicitWidth
        height: implicitHeight

        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusFull
            color: widgetButton.toggled
                ? Theme.c.colSecondaryContainer
                : (buttonMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
        }

        Icon {
            anchors.centerIn: parent
            name: widgetButton.materialSymbol
            size: Tokens.iconSizeLarge
            fill: widgetButton.toggled ? 1 : 0
            color: widgetButton.toggled
                ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurfaceVariant
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (event) => {
                if (!widgetButton.controller)
                    return
                if (event.button === Qt.RightButton) {
                    widgetButton.controller.requestRecenter(widgetButton.identifier)
                } else {
                    widgetButton.controller.toggleWidget(widgetButton.identifier)
                }
            }
        }
    }
}
