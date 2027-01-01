import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Notification list of the date and time panel (NOTIF-3, NOTIF-4, D-308,
// D-311): joined rows, newest first, above a status row with Do Not Disturb,
// the count and Clear all.
Rectangle {
    id: root

    component StatusButton: MorphButton {
        id: statusButton
        property string icon: ""
        property bool toggled: false
        implicitWidth: Tokens.controlNotificationButtonWidth
        implicitHeight: Tokens.controlNotificationStatusHeight
        leftRadius: toggled ? Tokens.controlNotificationButtonRadiusOn
            : height / 2
        pressedRadius: Tokens.controlNotificationButtonRadiusPressed
        color: toggled ? Theme.c.colPrimary : Theme.c.colLayer3Base
        contentColor: toggled ? Theme.c.colOnPrimary : Theme.c.colOnLayer3
        Icon {
            anchors.centerIn: parent
            name: statusButton.icon
            size: Tokens.controlNotificationIconSize
            fill: statusButton.toggled ? 1 : 0
            color: statusButton.contentColor
        }
    }

    radius: Tokens.controlCardRadius
    color: Theme.c.colLayer1
    clip: true

    Item {
        anchors.fill: parent
        anchors.margins: Tokens.controlCardPadding

        // Dots shared NotificationListView (D-219): grouped by app,
        // right-click expands, swipe/middle-click dismisses.
        NotificationListView {
            id: notificationList
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: statusRow.top
            anchors.bottomMargin: Tokens.controlCardPadding
            clip: true
            connected: true
            spacing: Tokens.controlConnectedGap
            notifications: ShellState.history
            onDismissRequested: (entry) => ShellState.dismissEntry(entry)
            onInvokeRequested: (entry) => ShellState.invokeEntry(entry)
            onActionRequested: (entry, identifier) =>
                ShellState.invokeAction(entry, identifier)
        }

        // Empty state "Nothing", compact enough for the smallest card.
        Row {
            anchors.centerIn: notificationList
            visible: ShellState.history.length === 0
                && notificationList.height >= emptyShape.height
            spacing: Tokens.controlNotificationEmptyGap

            MaterialShapeWrappedMaterialSymbol {
                id: emptyShape
                text: "notifications_active"
                iconSize: Tokens.iconSizeLarge
                padding: Tokens.gapLarge
                shape: MaterialShape.Shape.Cookie12Sided
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Nothing"
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            id: statusRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Tokens.gapSmall

            StatusButton {
                icon: "notifications_paused"
                toggled: ShellState.dnd
                onClicked: ShellState.setDnd(!ShellState.dnd)
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: ShellState.history.length
                    + (ShellState.history.length === 1
                        ? " notification" : " notifications")
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.controlToggleNameSize)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                textFormat: Text.PlainText
            }
            StatusButton {
                icon: "delete_sweep"
                onClicked: ShellState.clearHistory()
            }
        }
    }
}
