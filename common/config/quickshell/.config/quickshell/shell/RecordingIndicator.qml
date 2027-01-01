import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Visible recording indicator (REC-2, Phase 7, D-133). A small always-on-top
// pill below the bar on the active monitor while ~/.config/quickshell-state/
// recording.json reports an active recording (ShellState.recording via the
// FileView watcher): pulsing dot, elapsed time, region/full icon, audio icon
// when captured, and a Stop button that calls `record.sh stop`. Never takes
// focus; fullscreen apps keep recording (layer Overlay).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.recording
    property int tick: 0

    function elapsedText() {
        var t = tick
        var secs = Math.max(0, Math.floor(Date.now() / 1000) - Number(ShellState.recordingStarted || 0))
        var h = Math.floor(secs / 3600)
        var m = Math.floor((secs % 3600) / 60)
        var s = secs % 60
        var mm = (m < 10 ? "0" : "") + m
        var ss = (s < 10 ? "0" : "") + s
        if (h > 0)
            return h + ":" + mm + ":" + ss
        return mm + ":" + ss
    }

    screen: ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        right: true
    }
    margins {
        top: Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact) + Tokens.gapSmall
        right: Tokens.gapMedium
    }
    implicitWidth: pill.implicitWidth + Tokens.gapLarge * 2
    implicitHeight: Tokens.touchTarget
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-recording"

    Timer {
        interval: 1000
        repeat: true
        running: root.isOpen
        triggeredOnStart: true
        onTriggered: root.tick = root.tick + 1
    }

    Rectangle {
        id: pill
        anchors.fill: parent
        radius: Tokens.radiusFull
        color: Theme.c.colLayer0NoBlur
        border.width: Tokens.borderWidth
        border.color: Theme.c.colError

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            Rectangle {
                id: dot
                Layout.preferredWidth: 10
                Layout.preferredHeight: 10
                radius: Tokens.radiusFull
                color: Theme.c.colError
                opacity: 1
                SequentialAnimation on opacity {
                    running: !Theme.reduceMotion
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.25; duration: Tokens.durationSlowSpatial }
                    NumberAnimation { from: 0.25; to: 1; duration: Tokens.durationSlowSpatial }
                }
            }

            Text {
                text: root.elapsedText()
                color: Theme.c.colOnLayer0
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            Icon {
                name: ShellState.recordingMode === "full" ? "desktop_windows" : "crop_free"
                size: Tokens.iconSize
                color: Theme.c.colOnLayer0
            }

            Icon {
                visible: ShellState.recordingAudio
                name: "volume_up"
                size: Tokens.iconSize
                color: Theme.c.colOnLayer0
            }

            ShellButton {
                compact: true
                icon: "stop"
                text: "Stop"
                onClicked: ShellState.toggleRecording()
            }
        }
    }
}
