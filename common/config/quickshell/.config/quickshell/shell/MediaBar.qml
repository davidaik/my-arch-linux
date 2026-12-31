import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "shared"
import "shared/Tokens.js" as Tokens

// Media controls — bar module (MEDIA-1…4, D-35, D-170 — dots-hyprland Media):
// a 20 px filled progress ring with the pause/music_note icon and the centered
// "Title • Artist" text in 15 px colOnLayer1. Updates live on track change or
// player switch; shows "No media" and never crashes when no player exists
// (MEDIA-3). Middle click toggles play/pause, Back/Right previous/next, left
// click opens the control center (media card).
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
    readonly property string trackText: {
        if (!root.hasPlayer)
            return "No media"
        var title = String(root.activePlayer.trackTitle || "Unknown Title")
        var artist = String(root.activePlayer.trackArtist || "")
        return artist !== "" ? (title + " • " + artist) : title
    }

    implicitWidth: rowLayout.implicitWidth + rowLayout.spacing * 2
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

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            | Qt.BackButton | Qt.ForwardButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (event) => {
            if (!root.hasPlayer) {
                if (event.button === Qt.LeftButton)
                    ShellState.togglePanel("control", ShellState.activeScreen, -1)
                return
            }
            if (event.button === Qt.MiddleButton)
                root.activePlayer.togglePlaying()
            else if (event.button === Qt.BackButton)
                root.activePlayer.previous()
            else if (event.button === Qt.ForwardButton || event.button === Qt.RightButton)
                root.activePlayer.next()
            else if (event.button === Qt.LeftButton)
                ShellState.togglePanel("control", ShellState.activeScreen, -1)
        }
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        spacing: Tokens.barMediaGap

        ClippedFilledCircularProgress {
            Layout.alignment: Qt.AlignVCenter
            implicitSize: Tokens.barMediaRingSize
            lineWidth: Tokens.barResourceLineWidth
            value: root.progress
            colPrimary: Theme.c.colOnSecondaryContainer

            Icon {
                anchors.centerIn: parent
                name: root.hasPlayer && root.activePlayer.isPlaying ? "pause" : "music_note"
                size: Tokens.barResourceIconSize
                fill: 1
                color: Theme.c.m3onSecondaryContainer
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.rightMargin: rowLayout.spacing
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.trackText
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
