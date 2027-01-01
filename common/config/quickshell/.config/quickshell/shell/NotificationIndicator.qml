import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Notification icon beside the bar clock (BAR-12, D-312): shown while there are
// unread notifications or Do Not Disturb is on (notifications_paused icon).
// Unread marker (D-197 — dots NotificationUnreadCount): an 8 px dot, or the
// count in a badge when "Unread indicator: show count" is on.
Item {
    id: root

    readonly property bool shown: ShellState.unread > 0 || ShellState.dnd
    property color color: Theme.c.colOnLayer1

    visible: shown
    implicitWidth: notificationIcon.implicitWidth
    implicitHeight: notificationIcon.implicitHeight

    Icon {
        id: notificationIcon
        anchors.centerIn: parent
        name: ShellState.dnd ? "notifications_paused" : "notifications"
        size: Tokens.barIndicatorIconSize
        color: root.color
    }

    Rectangle {
        id: unreadBadge
        readonly property bool showCount: ShellSettings.barUnreadCount
        visible: !ShellState.dnd && ShellState.unread > 0
        anchors {
            right: parent.right
            top: parent.top
            rightMargin: showCount ? 0 : 1
            topMargin: showCount ? 0 : 3
        }
        radius: Tokens.radiusFull
        color: root.color
        implicitWidth: showCount
            ? Math.max(unreadCountText.implicitWidth,
                unreadCountText.implicitHeight)
            : Tokens.barIndicatorDotSize
        implicitHeight: implicitWidth

        StyledText {
            id: unreadCountText
            visible: unreadBadge.showCount
            anchors.centerIn: parent
            text: String(ShellState.unread)
            color: Theme.c.colLayer0
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
        }
    }
}
