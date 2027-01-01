import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "shared"
import "shared/Tokens.js" as Tokens

// Status indicators (BAR-4, BAR-7/8/10/13, D-170, D-309): 19 px icons with
// 15 px gaps — muted sink, muted source, keyboard layout, network and
// Bluetooth. The notification icon is beside the clock (D-312). Plain icons without a background, hover effect or click action: the bar area they
// sit in opens the control center.
// Vertical mode for the left/right bar (D-195): the same indicators in one
// column.
Item {
    id: root

    property bool vertical: false
    property var sink: Pipewire.defaultAudioSink
    property var source: Pipewire.defaultAudioSource
    readonly property bool sinkMuted: sink && sink.audio ? !!sink.audio.muted : false
    readonly property bool sourceMuted: source && source.audio ? !!source.audio.muted : false
    readonly property color textColor: Theme.c.colOnLayer0

    implicitWidth: indicatorsGrid.implicitWidth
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
