import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Notification bell (BAR-12): opens/toggles the notification history panel;
// badge shows notifications received since the panel was last opened; the icon
// reflects Do Not Disturb.
Item {
    id: root

    signal activated()

    implicitWidth: 32
    implicitHeight: Tokens.barHeight

    Rectangle {
        anchors.centerIn: parent
        width: 30
        height: 30
        radius: Tokens.radiusSmall
        color: bellMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent"

        Icon {
            anchors.centerIn: parent
            name: ShellState.dnd ? "notifications_off" : "notifications"
            size: Tokens.iconSize
            color: ShellState.dnd ? Theme.c.colSubtext : Theme.c.colOnLayer0
        }

        Rectangle {
            visible: ShellState.unread > 0 && !ShellState.dnd
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 1
            anchors.topMargin: 1
            width: Math.max(14, badgeText.implicitWidth + 6)
            height: 14
            radius: Tokens.radiusFull
            color: Theme.c.colError

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: ShellState.unread > 99 ? "99+" : String(ShellState.unread)
                color: Theme.c.colOnError
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }

    MouseArea {
        id: bellMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
