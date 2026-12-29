import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "shared"
import "shared/Tokens.js" as Tokens

// Audio menu body (AUDIO-1…5, BAR-8, Phase 7, D-129). Backed by PipeWire
// through Quickshell.Services.Pipewire (SHELL-4/AUDIO-5: hotplug and changes
// made elsewhere update the menu and bar icon live):
//   AUDIO-1  output devices (sinks), active marked, click selects default
//   AUDIO-2  output volume slider and mute toggle
//   AUDIO-3  input devices (sources), active marked, click selects default
//   AUDIO-4  input volume slider and mute toggle
//   AUDIO-6  per-app volume is out of scope for v1
Item {
    id: root

    readonly property var sinkList: {
        var out = []
        var nodes = Pipewire.nodes.values
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i]
            if (n && n.audio && n.isSink && !n.isStream)
                out.push(n)
        }
        out.sort(function (a, b) {
            return nodeLabel(a).toLowerCase().localeCompare(nodeLabel(b).toLowerCase())
        })
        return out
    }

    readonly property var sourceList: {
        var out = []
        var nodes = Pipewire.nodes.values
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i]
            if (n && n.audio && !n.isSink && !n.isStream
                && String(n.name || "").indexOf(".monitor") < 0)
                out.push(n)
        }
        out.sort(function (a, b) {
            return nodeLabel(a).toLowerCase().localeCompare(nodeLabel(b).toLowerCase())
        })
        return out
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource
    readonly property var sinkAudio: defaultSink && defaultSink.audio ? defaultSink.audio : null
    readonly property var sourceAudio: defaultSource && defaultSource.audio ? defaultSource.audio : null

    property real outVolume: sinkAudio ? sinkAudio.volume : 0
    property bool outMuted: sinkAudio ? sinkAudio.muted : false
    property real micVolume: sourceAudio ? sourceAudio.volume : 0
    property bool micMuted: sourceAudio ? sourceAudio.muted : false

    implicitHeight: col.implicitHeight

    function nodeLabel(n) {
        if (!n)
            return ""
        var d = String(n.description || "")
        if (d !== "")
            return d
        var nn = String(n.nickname || "")
        if (nn !== "")
            return nn
        return String(n.name || "Audio device")
    }

    function nodeDetail(n) {
        if (!n)
            return ""
        var d = String(n.description || "")
        var nn = String(n.nickname || "")
        if (d !== "" && nn !== "" && nn !== d)
            return nn
        return ""
    }

    function syncAudio() {
        if (sinkAudio) {
            outVolume = sinkAudio.volume
            outMuted = sinkAudio.muted
        }
        if (sourceAudio) {
            micVolume = sourceAudio.volume
            micMuted = sourceAudio.muted
        }
    }

    Component.onCompleted: syncAudio()

    Connections {
        target: root
        function onSinkAudioChanged() { root.syncAudio() }
        function onSourceAudioChanged() { root.syncAudio() }
    }

    Connections {
        target: root.sinkAudio
        function onVolumeChanged() {
            if (root.sinkAudio)
                root.outVolume = root.sinkAudio.volume
        }
        function onMutedChanged() {
            if (root.sinkAudio)
                root.outMuted = root.sinkAudio.muted
        }
    }

    Connections {
        target: root.sourceAudio
        function onVolumeChanged() {
            if (root.sourceAudio)
                root.micVolume = root.sourceAudio.volume
        }
        function onMutedChanged() {
            if (root.sourceAudio)
                root.micMuted = root.sourceAudio.muted
        }
    }

    // Bind every node so audio properties (volume/mute) are valid (AUDIO-5).
    PwObjectTracker {
        objects: Pipewire.nodes.values
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.gapSmall

        // --- Output (AUDIO-1, AUDIO-2) ---------------------------------------
        Text {
            Layout.fillWidth: true
            text: "Output"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightTitle
            textFormat: Text.PlainText
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: root.outMuted ? "volume_off" : "volume_up"
                selected: root.outMuted
                onClicked: {
                    if (root.sinkAudio) {
                        root.sinkAudio.muted = !root.outMuted
                        root.outMuted = !root.outMuted
                    }
                }
            }
            Slider {
                Layout.fillWidth: true
                enabled: root.sinkAudio !== null
                value: root.outVolume
                onMoved: (v) => {
                    root.outVolume = v
                    if (root.sinkAudio)
                        root.sinkAudio.volume = v
                }
            }
            Text {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.outVolume * 100) + "%"
                color: Theme.c.colSubtext
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.sinkList.length === 0
            text: "No audio output devices found"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(sinkColumn.implicitHeight, Tokens.listMaxHeight / 2)
            visible: root.sinkList.length > 0
            contentWidth: width
            contentHeight: sinkColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: sinkColumn
                width: parent.width
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.sinkList
                    delegate: MenuRow {
                        id: sinkRow
                        required property var modelData
                        required property int index

                        width: sinkColumn.width
                        icon: modelData === root.defaultSink ? "check_circle" : "speaker"
                        title: root.nodeLabel(modelData)
                        subtitle: root.nodeDetail(modelData)
                        active: modelData === root.defaultSink
                        onClicked: {
                            if (modelData !== root.defaultSink)
                                Pipewire.preferredDefaultAudioSink = modelData
                        }
                    }
                }
            }
        }

        // --- Input (AUDIO-3, AUDIO-4) ----------------------------------------
        Text {
            Layout.fillWidth: true
            text: "Input"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightTitle
            textFormat: Text.PlainText
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: root.micMuted ? "mic_off" : "mic"
                selected: root.micMuted
                onClicked: {
                    if (root.sourceAudio) {
                        root.sourceAudio.muted = !root.micMuted
                        root.micMuted = !root.micMuted
                    }
                }
            }
            Slider {
                Layout.fillWidth: true
                enabled: root.sourceAudio !== null
                value: root.micVolume
                onMoved: (v) => {
                    root.micVolume = v
                    if (root.sourceAudio)
                        root.sourceAudio.volume = v
                }
            }
            Text {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.micVolume * 100) + "%"
                color: Theme.c.colSubtext
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.sourceList.length === 0
            text: "No audio input devices found"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(sourceColumn.implicitHeight, Tokens.listMaxHeight / 2)
            visible: root.sourceList.length > 0
            contentWidth: width
            contentHeight: sourceColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: sourceColumn
                width: parent.width
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.sourceList
                    delegate: MenuRow {
                        id: sourceRow
                        required property var modelData
                        required property int index

                        width: sourceColumn.width
                        icon: modelData === root.defaultSource ? "check_circle" : "mic"
                        title: root.nodeLabel(modelData)
                        subtitle: root.nodeDetail(modelData)
                        active: modelData === root.defaultSource
                        onClicked: {
                            if (modelData !== root.defaultSource)
                                Pipewire.preferredDefaultAudioSource = modelData
                        }
                    }
                }
            }
        }
    }
}
