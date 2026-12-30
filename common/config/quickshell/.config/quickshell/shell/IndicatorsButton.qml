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

            Rectangle {
                visible: !ShellState.dnd && ShellState.unread > 0
                anchors {
                    right: parent.right
                    top: parent.top
                    rightMargin: 1
                    topMargin: 3
                }
                implicitWidth: Tokens.barIndicatorDotSize
                implicitHeight: Tokens.barIndicatorDotSize
                radius: Tokens.radiusFull
                color: Theme.c.colOnLayer0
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
