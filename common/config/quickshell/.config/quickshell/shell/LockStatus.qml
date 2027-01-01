import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// User, keyboard layout and battery of the Horizon and Cookie window lock
// screens (D-336), each shown as set in Settings > Lock Screen.
Row {
    id: root

    required property var surface
    property color color: Theme.c.colOnSurfaceVariant
    property color errorColor: Theme.c.colError
    property real fontSize: Theme.fs(Tokens.fontSizeHuge)
    property bool withUser: true

    spacing: fontSize * 1.2

    Entry {
        visible: root.withUser && root.surface.showUser
        symbol: "person"
        text: root.surface.context.username
    }
    Entry {
        visible: ShellSettings.lockShowLayout
        symbol: "keyboard_alt"

        XkbIndicator {
            anchors.verticalCenter: parent.verticalCenter
            alwaysVisible: ShellSettings.lockShowLayout
            color: root.color
            fontSize: root.fontSize
        }
    }
    Entry {
        visible: root.surface.showBattery
        symbol: root.surface.batteryCharging ? "bolt" : "battery_android_full"
        text: Math.round(root.surface.batteryPercentage) + "%"
        color: root.surface.batteryLow ? root.errorColor : root.color
    }

    component Entry: Row {
        id: entry

        property string symbol: ""
        property string text: ""
        property color color: root.color

        spacing: root.fontSize * 0.35

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: entry.symbol
            size: Math.round(root.fontSize * 1.15)
            fill: 1
            color: entry.color
        }
        StyledText {
            visible: entry.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: entry.text
            color: entry.color
            font.pixelSize: root.fontSize
            font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
        }
    }
}
