import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Sleep, restart and power off as connected Material 3 Expressive buttons, for
// the Horizon and Cookie window lock screens (D-336). Restart and power off stay
// selected while they wait for the password (lockRequirePasswordToPower).
Row {
    id: root

    required property var surface
    property real buttonWidth: 72
    property real buttonHeight: 88

    spacing: Math.max(Tokens.controlConnectedGap, Math.round(buttonHeight * 0.04))

    PowerButton {
        symbol: "dark_mode"
        label: "Sleep"
        leftRadius: height / 2
        onClicked: root.surface.sleep()
    }
    PowerButton {
        symbol: "restart_alt"
        label: "Restart"
        action: LockContext.Action.Reboot
    }
    PowerButton {
        symbol: "power_settings_new"
        label: "Power off"
        action: LockContext.Action.Poweroff
        rightRadius: height / 2
    }

    component PowerButton: MorphButton {
        id: button

        property string symbol: ""
        property string label: ""
        property int action: LockContext.Action.Unlock
        readonly property real innerRadius: Math.max(Tokens.controlRadiusInner, height * 0.14)
        readonly property bool selected: action !== LockContext.Action.Unlock
            && root.surface.context.targetAction === action

        width: root.buttonWidth
        height: root.buttonHeight
        leftRadius: selected ? height / 2 : innerRadius
        rightRadius: selected ? height / 2 : innerRadius
        color: selected ? Theme.c.colPrimary : Theme.c.colSurfaceContainer
        contentColor: selected ? Theme.c.colOnPrimary : Theme.c.colOnSurfaceVariant
        Accessible.role: Accessible.Button
        Accessible.name: label
        onClicked: if (action !== LockContext.Action.Unlock)
            root.surface.powerAction(action)

        Icon {
            anchors.centerIn: parent
            name: button.symbol
            size: Math.round(Math.max(Tokens.iconSizeLarge, root.buttonHeight * 0.33))
            fill: button.selected ? 1 : 0
            color: button.contentColor
        }
    }
}
