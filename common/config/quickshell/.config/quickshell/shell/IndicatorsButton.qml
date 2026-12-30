import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "shared"
import "shared/Tokens.js" as Tokens

// Right indicator cluster (BAR-4, BAR-7/8/10/12/13, D-170 — dots-hyprland
// right-sidebar button): a circular button holding 19 px indicators with 15 px
// gaps — muted sink, muted source, keyboard layout, notifications + unread dot
// (DND icon notifications_paused), network and Bluetooth. The button opens the
// control center (dots toggles its right sidebar); toggled while the control
// center is open.
// Vertical mode for the left/right bar (D-195): the same indicators in one
// column.
BarButton {
    id: root

    property bool vertical: false
    property var sink: Pipewire.defaultAudioSink
    property var source: Pipewire.defaultAudioSource
    readonly property bool sinkMuted: sink && sink.audio ? !!sink.audio.muted : false
    readonly property bool sourceMuted: source && source.audio ? !!source.audio.muted : false
    readonly property bool notificationsShown: ShellState.unread > 0 || ShellState.dnd
    readonly property color textColor: root.toggled
        ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer0

    implicitWidth: indicatorsGrid.implicitWidth + Tokens.barIndicatorPadX * 2
    implicitHeight: indicatorsGrid.implicitHeight + Tokens.barIndicatorPadY * 2

    PwObjectTracker {
        objects: root.sink && root.source ? [root.sink, root.source]
            : (root.sink ? [root.sink] : (root.source ? [root.source] : []))
    }

    GridLayout {
        id: indicatorsGrid
        anchors.centerIn: parent
        columns: root.vertical ? 1 : -1
        columnSpacing: Tokens.barIndicatorGap
        rowSpacing: Tokens.barIndicatorGap

        Icon {
            visible: root.sinkMuted
            name: "volume_off"
            size: Tokens.barIndicatorIconSize
            color: root.textColor
            Layout.alignment: Qt.AlignCenter
        }

        Icon {
            visible: root.sourceMuted
            name: "mic_off"
            size: Tokens.barIndicatorIconSize
            color: root.textColor
            Layout.alignment: Qt.AlignCenter
        }

        XkbIndicator {
            Layout.alignment: Qt.AlignCenter
            color: root.textColor
        }

        Item {
            visible: root.notificationsShown
            Layout.alignment: Qt.AlignCenter
            implicitWidth: visible ? notificationIcon.implicitWidth : 0
            implicitHeight: visible ? notificationIcon.implicitHeight : 0

            Icon {
                id: notificationIcon
                anchors.centerIn: parent
                name: ShellState.dnd ? "notifications_paused" : "notifications"
                size: Tokens.barIndicatorIconSize
                color: root.textColor
            }

            // Unread indicator (BAR-12, SETTINGS-2, D-197 — dots
            // NotificationUnreadCount): an 8 px dot, or the unread count in a
            // colOnLayer0 badge when "Unread indicator: show count" is on.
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
                color: Theme.c.colOnLayer0
                z: 1
                implicitWidth: showCount
                    ? Math.max(unreadCountText.implicitWidth,
                        unreadCountText.implicitHeight)
                    : Tokens.barIndicatorDotSize
                implicitHeight: implicitWidth

                Text {
                    id: unreadCountText
                    visible: unreadBadge.showCount
                    anchors.centerIn: parent
                    text: String(ShellState.unread)
                    color: Theme.c.colLayer0
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }

        NetworkIndicator {
            Layout.alignment: Qt.AlignCenter
            color: root.textColor
        }

        BluetoothIndicator {
            Layout.alignment: Qt.AlignCenter
            color: root.textColor
        }
    }
}
