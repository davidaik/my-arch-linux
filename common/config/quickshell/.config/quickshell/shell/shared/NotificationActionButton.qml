import QtQuick
import "Tokens.js" as Tokens

// Notification action button (D-219, D-314): one segment of the connected
// button group at the bottom of a notification. The app's first action is
// `primary` (filled), the others are tonal; `symbol` makes a narrow icon
// button. On critical notifications the error roles replace both.
MorphButton {
    id: root

    property string buttonText: ""
    property string symbol: ""
    property bool primary: false
    property bool critical: false
    // Ends of the connected group.
    property bool first: false
    property bool last: false

    implicitHeight: Tokens.notificationActionHeight
    implicitWidth: symbol !== "" ? Tokens.notificationIconButtonWidth
        : label.implicitWidth + Tokens.notificationActionPadX * 2
    leftRadius: first ? height / 2 : Tokens.controlRadiusInner
    rightRadius: last ? height / 2 : Tokens.controlRadiusInner
    morphLeft: first
    morphRight: last
    color: critical
        ? (primary ? Theme.c.colError : Theme.c.colErrorContainerActive)
        : (primary ? Theme.c.colPrimary : Theme.c.colSecondaryContainer)
    contentColor: critical
        ? (primary ? Theme.c.colOnError : Theme.c.colOnErrorContainer)
        : (primary ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer)

    StyledText {
        id: label
        anchors.centerIn: parent
        visible: root.symbol === ""
        text: root.buttonText
        font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
        color: root.contentColor
    }
    MaterialSymbol {
        anchors.centerIn: parent
        visible: root.symbol !== ""
        text: root.symbol
        iconSize: Tokens.controlNotificationIconSize
        color: root.contentColor
    }
}
