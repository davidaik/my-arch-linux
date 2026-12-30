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
BarButton {
    id: root

    property var sink: Pipewire.defaultAudioSink
    property var source: Pipewire.defaultAudioSource
    readonly property bool sinkMuted: sink && sink.audio ? !!sink.audio.muted : false
    readonly property bool sourceMuted: source && source.audio ? !!source.audio.muted : false
    readonly property bool notificationsShown: ShellState.unread > 0 || ShellState.dnd
    readonly property color textColor: root.toggled
        ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer0

    implicitWidth: indicatorsRow.implicitWidth + Tokens.barIndicatorPadX * 2
    implicitHeight: indicatorsRow.implicitHeight + Tokens.barIndicatorPadY * 2

    PwObjectTracker {
        objects: root.sink && root.source ? [root.sink, root.source]
            : (root.sink ? [root.sink] : (root.source ? [root.source] : []))
    }

    RowLayout {
        id: indicatorsRow
        anchors.centerIn: parent
        spacing: 0

        readonly property real realSpacing: Tokens.barIndicatorGap

        Icon {
            visible: root.sinkMuted
            name: "volume_off"
            size: Tokens.barIndicatorIconSize
            color: root.textColor
            Layout.fillHeight: true
            Layout.rightMargin: visible ? indicatorsRow.realSpacing : 0
            Behavior on Layout.rightMargin {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Icon {
            visible: root.sourceMuted
            name: "mic_off"
            size: Tokens.barIndicatorIconSize
            color: root.textColor
            Layout.fillHeight: true
            Layout.rightMargin: visible ? indicatorsRow.realSpacing : 0
            Behavior on Layout.rightMargin {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.OutCubic
                }
            }
        }

        XkbIndicator {
            Layout.fillHeight: true
            Layout.rightMargin: indicatorsRow.realSpacing
            color: root.textColor
        }

        Item {
            visible: root.notificationsShown
            Layout.fillHeight: true
            Layout.rightMargin: visible ? indicatorsRow.realSpacing : 0
            implicitWidth: visible ? notificationIcon.implicitWidth : 0
            implicitHeight: visible ? notificationIcon.implicitHeight : 0
            Behavior on Layout.rightMargin {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.OutCubic
                }
            }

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
            Layout.fillHeight: true
            color: root.textColor
        }

        BluetoothIndicator {
            Layout.fillHeight: true
            Layout.leftMargin: indicatorsRow.realSpacing
            color: root.textColor
        }
    }
}
