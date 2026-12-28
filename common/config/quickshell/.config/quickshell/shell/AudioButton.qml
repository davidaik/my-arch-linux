import QtQuick
import Quickshell.Services.Pipewire
import "../shared"
import "../shared/Tokens.js" as Tokens

// Audio button (BAR-8): reflects the default sink's volume/mute live through
// PipeWire (SHELL-4, AUDIO-5); click opens the audio menu (wired in Phase 7).
ShellButton {
    id: root

    property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool muted: audio ? !!audio.muted : false
    readonly property real volume: audio ? audio.volume : 0

    compact: true
    iconSize: Tokens.iconSize
    icon: muted || volume <= 0
        ? "volume_off"
        : (volume < 0.5 ? "volume_down" : "volume_up")
    text: ""

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
}
