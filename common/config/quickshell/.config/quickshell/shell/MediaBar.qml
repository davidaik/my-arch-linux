import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "shared"
import "shared/Tokens.js" as Tokens

// Media controls — bar module (MEDIA-1…4, D-35): active MPRIS player with
// album art, title, artist, playback progress and previous/play-pause/next
// controls; updates live on track change or player switch; shows an empty
// state and never crashes when no player exists (MEDIA-3).
Item {
    id: root

    readonly property var players: Mpris.players.values
    readonly property var activePlayer: {
        var list = root.players
        if (!list || list.length === 0)
            return null
        for (var i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing)
                return list[i]
        }
        for (var j = 0; j < list.length; j++) {
            if (list[j].isPlaying)
                return list[j]
        }
        return list[0]
    }
    readonly property bool hasPlayer: activePlayer !== null && activePlayer !== undefined
    readonly property real progress: {
        if (!hasPlayer || !activePlayer.length || activePlayer.length <= 0)
            return 0
        return Math.max(0, Math.min(1, activePlayer.position / activePlayer.length))
    }

    implicitWidth: content.implicitWidth
    implicitHeight: Tokens.barHeight

    // Keep the position binding live while a track plays (MprisPlayer position
    // updates only when the signal is emitted — Quickshell MPRIS docs).
    Timer {
        interval: 1000
        repeat: true
        running: root.hasPlayer && root.activePlayer.isPlaying
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionChanged)
                root.activePlayer.positionChanged()
        }
    }

    RowLayout {
        id: content
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall

        // Album art (or a music-note fallback)
        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: Tokens.radiusVerySmall
            color: Theme.c.colLayer1
            clip: true

            Image {
                id: art
                anchors.fill: parent
                visible: root.hasPlayer && root.activePlayer.trackArtUrl !== ""
                source: root.hasPlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }

            Icon {
                anchors.centerIn: parent
                visible: !art.visible
                name: root.hasPlayer ? "music_note" : "music_off"
                size: Tokens.iconSize
                color: Theme.c.colSubtext
            }
        }

        ColumnLayout {
            spacing: 0
            Layout.maximumWidth: 150

            Text {
                Layout.fillWidth: true
                text: root.hasPlayer
                    ? (root.activePlayer.trackTitle || "Unknown Title")
                    : "No media"
                elide: Text.ElideRight
                color: root.hasPlayer ? Theme.c.colOnLayer0 : Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            Text {
                visible: root.hasPlayer
                Layout.fillWidth: true
                text: root.hasPlayer ? (root.activePlayer.trackArtist || "Unknown Artist") : ""
                elide: Text.ElideRight
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            // Playback progress
            Rectangle {
                visible: root.hasPlayer
                Layout.preferredWidth: 120
                Layout.preferredHeight: 2
                radius: 1
                color: Theme.c.colOutlineVariant

                Rectangle {
                    width: parent.width * root.progress
                    height: parent.height
                    radius: 1
                    color: Theme.c.colPrimary
                }
            }
        }

        // Controls (MEDIA-2)
        Row {
            visible: root.hasPlayer
            spacing: 0

            ShellButton {
                compact: true
                icon: "skip_previous"
                enabled: root.hasPlayer && root.activePlayer.canGoPrevious
                onClicked: if (root.hasPlayer) root.activePlayer.previous()
            }

            ShellButton {
                compact: true
                icon: root.hasPlayer && root.activePlayer.isPlaying ? "pause" : "play_arrow"
                enabled: root.hasPlayer && root.activePlayer.canTogglePlaying
                onClicked: if (root.hasPlayer) root.activePlayer.togglePlaying()
            }

            ShellButton {
                compact: true
                icon: "skip_next"
                enabled: root.hasPlayer && root.activePlayer.canGoNext
                onClicked: if (root.hasPlayer) root.activePlayer.next()
            }
        }
    }
}
