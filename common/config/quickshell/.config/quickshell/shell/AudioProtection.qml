import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Audio earbang protection (SETTINGS-2, D-196 — dots-hyprland
// Audio.qml protection). Watches the default PipeWire sink's volume and
// rejects:
//   - sudden increases larger than audioProtectionMaxIncrease percent
//     (reverts to the previous level and shows an OSD message), and
//   - levels above audioProtectionMaxAllowed percent (clamps to the previous
//     level or the cap), plus the hard 200 % ceiling.
// The first observed value after the sink changes (or protection is enabled)
// is accepted as the baseline, so connecting/resuming does not trip it.
Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink && sink.audio ? sink.audio : null
    readonly property real hardMaxValue: 2.0

    property bool lastReady: false
    property real lastVolume: 0

    function resetBaseline() {
        lastReady = false
        lastVolume = 0
    }

    function handleVolume() {
        var audio = root.sinkAudio
        if (!audio)
            return
        var newVolume = audio.volume
        if (typeof newVolume !== "number" || isNaN(newVolume)) {
            resetBaseline()
            return
        }
        if (!ShellSettings.audioProtection) {
            lastVolume = newVolume
            lastReady = true
            return
        }
        if (!root.lastReady) {
            root.lastVolume = newVolume
            root.lastReady = true
            return
        }
        var maxAllowedIncrease = ShellSettings.audioProtectionMaxIncrease / 100
        var maxAllowed = ShellSettings.audioProtectionMaxAllowed / 100
        if (newVolume - root.lastVolume > maxAllowedIncrease) {
            audio.volume = root.lastVolume
            ShellState.showOsdMessage("Audio protection", "Illegal increment")
        } else if (newVolume > maxAllowed || newVolume > root.hardMaxValue) {
            ShellState.showOsdMessage("Audio protection", "Exceeded max allowed")
            audio.volume = Math.min(root.lastVolume, maxAllowed)
        }
        root.lastVolume = audio.volume
    }

    onSinkAudioChanged: resetBaseline()

    Connections {
        target: root.sinkAudio
        function onVolumeChanged() {
            root.handleVolume()
        }
    }

    Connections {
        target: ShellSettings
        function onAudioProtectionChanged() {
            root.resetBaseline()
        }
        function onAudioProtectionMaxIncreaseChanged() {
            root.resetBaseline()
        }
        function onAudioProtectionMaxAllowedChanged() {
            root.resetBaseline()
        }
    }

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
}
