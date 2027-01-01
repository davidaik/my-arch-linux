import QtQuick
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens

// Notification action button — dots-hyprland NotificationActionButton
// (D-219). 34 px rounded button; critical notifications use secondary
// container colours, others layer-4 colours. Shows `symbol` instead of the text
// when set.
RippleButton {
    id: root

    property var urgency: NotificationUrgency.Normal
    property string symbol: ""
    readonly property color contentColor: urgency === NotificationUrgency.Critical
        ? Theme.c.m3onSurfaceVariant : Theme.c.m3onSurface

    implicitHeight: 34
    horizontalPadding: 15
    buttonRadius: Tokens.radiusSmall
    colBackground: root.urgency === NotificationUrgency.Critical
        ? Theme.c.colSecondaryContainer : Theme.c.colLayer4
    colBackgroundHover: root.urgency === NotificationUrgency.Critical
        ? Theme.c.colSecondaryContainerHover : Theme.c.colLayer4Hover
    colRipple: root.urgency === NotificationUrgency.Critical
        ? Theme.c.colSecondaryContainerActive : Theme.c.colLayer4Active

    contentItem: Item {
        implicitWidth: label.implicitWidth
        implicitHeight: label.implicitHeight

        StyledText {
            id: label
            anchors.fill: parent
            visible: root.symbol === ""
            horizontalAlignment: Text.AlignHCenter
            text: root.buttonText
            color: root.contentColor
        }
        MaterialSymbol {
            anchors.centerIn: parent
            visible: root.symbol !== ""
            text: root.symbol
            iconSize: Tokens.fontSizeLarger
            color: root.contentColor
        }
    }
}
