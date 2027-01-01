import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Notification list of the date and time panel (NOTIF-3, NOTIF-4, D-308,
// D-311): joined rows, newest first, above a status row with Do Not Disturb,
// the count and Clear all, which can be undone for a few seconds (D-314).
Rectangle {
    id: root

    component StatusButton: MorphButton {
        id: statusButton
        property string icon: ""
        property bool toggled: false
        property string tooltip: ""
        opacity: interactive ? 1 : Tokens.notificationDisabledOpacity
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
        StyledToolTip {
            extraVisibleCondition: true
            text: statusButton.tooltip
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

        // Empty state, compact enough for the smallest card.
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
                text: "You're all caught up"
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
                tooltip: ShellState.dnd ? "Turn off Do Not Disturb"
                    : "Do Not Disturb"
                onClicked: ShellState.setDnd(!ShellState.dnd)
            }
            Item {
                visible: undoButton.visible
                Layout.fillWidth: true
            }
            MorphButton {
                id: undoButton
                visible: ShellState.clearedEntries.length > 0
                implicitWidth: undoContent.implicitWidth
                    + Tokens.notificationActionPadX * 2
                implicitHeight: Tokens.controlNotificationStatusHeight
                pressedRadius: Tokens.controlNotificationButtonRadiusPressed
                color: Theme.c.colSecondaryContainer
                contentColor: Theme.c.colOnSecondaryContainer
                onClicked: ShellState.undoClear()
                Row {
                    id: undoContent
                    anchors.centerIn: parent
                    spacing: Tokens.gapSmall
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "undo"
                        size: Tokens.controlNotificationIconSize
                        color: undoButton.contentColor
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Undo clear"
                        font.variableAxes: Tokens.roundedAxes(
                            Tokens.weightEmphasized)
                        color: undoButton.contentColor
                    }
                }
            }
            Item {
                visible: undoButton.visible
                Layout.fillWidth: true
            }
            Text {
                visible: !undoButton.visible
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
                tooltip: "Clear all"
                interactive: ShellState.history.length > 0
                onClicked: ShellState.clearHistory()
            }
        }
    }
}
