pragma Singleton

// MediaSession — which player the control-center media card and the bar module
// show, and whether the user dismissed it (MEDIA-4, D-308, D-310).
//
// Both show the playing player, otherwise the last one that played while
// it is paused. dismiss() hides them, also when the same player is paused or
// keeps playing; they come back only when some player starts playing. The
// dismissal is kept in $XDG_RUNTIME_DIR, so it survives shell reloads and
// restarts and ends with the login session. (PersistentProperties would be lost
// on the hard reload that the control-center reload button performs.)

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    property var lastActive: null
    property bool dismissed: false
    readonly property var player: {
        const list = Mpris.players.values || []
        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing)
                return list[i]
        }
        if (lastActive && list.indexOf(lastActive) >= 0
            && lastActive.playbackState === MprisPlaybackState.Paused)
            return lastActive
        for (let j = 0; j < list.length; j++) {
            if (list[j].playbackState === MprisPlaybackState.Paused)
                return list[j]
        }
        return null
    }
    readonly property bool shown: player !== null && !dismissed

    // Some players report a short stop between two tracks; that is not a new
    // playback start.
    readonly property int trackGap: 1000
    // Players that already exist when the shell (re)loads are not new starts.
    property bool ready: false

    // Called by shell.qml so the singleton exists from shell start and follows
    // playback while the control center is closed.
    function start() {
    }

    function dismiss() {
        setDismissed(true)
    }

    function setDismissed(value) {
        if (dismissed === value)
            return
        dismissed = value
        dismissedFile.setText(value ? "1\n" : "0\n")
    }

    FileView {
        id: dismissedFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-media-dismissed"
        // Loaded before the media is first shown, so it does not flash.
        blockLoading: true
        printErrors: false
        onLoaded: root.dismissed = text().trim() === "1"
    }

    Timer {
        interval: 1000
        running: true
        onTriggered: root.ready = true
    }

    Instantiator {
        model: Mpris.players

        delegate: QtObject {
            id: tracker
            required property var modelData
            readonly property bool playing:
                modelData.playbackState === MprisPlaybackState.Playing
            property real stoppedAt: 0

            function started() {
                root.lastActive = modelData
                if (root.ready && Date.now() - stoppedAt > root.trackGap)
                    root.setDismissed(false)
            }

            onPlayingChanged: {
                if (playing)
                    started()
                else
                    stoppedAt = Date.now()
            }
            Component.onCompleted: {
                if (playing)
                    started()
            }
        }
    }
}
