import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Media controls — bar module (MEDIA-1…4, D-35, D-170 — dots-hyprland Media):
// a 20 px filled progress ring with the pause/music_note icon and the centered
// "Title • Artist" text in 15 px colOnLayer1. MediaSession decides which player
// is shown and when: while media plays or is paused, until it is dismissed in
// the control center (D-310). Middle click toggles play/pause, Back/Right
// previous/next, left click opens the control center (media card).
Item {
    id: root

    readonly property var player: MediaSession.player
    readonly property bool playing: player !== null && player.isPlaying
    readonly property real progress: player && player.length > 0
        ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    readonly property string trackText: {
        if (!player)
            return ""
        const title = player.trackTitle || "Unknown Title"
        return player.trackArtist ? title + " • " + player.trackArtist : title
    }

    visible: MediaSession.shown
    implicitWidth: rowLayout.implicitWidth + rowLayout.spacing * 2
    implicitHeight: Tokens.barHeight

    // Keep the position binding live while a track plays (MprisPlayer position
    // updates only when the signal is emitted — Quickshell MPRIS docs).
    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.playing
        onTriggered: root.player.positionChanged()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            | Qt.BackButton | Qt.ForwardButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (event) => {
            if (!root.player)
                return
            if (event.button === Qt.MiddleButton)
                root.player.togglePlaying()
            else if (event.button === Qt.BackButton)
                root.player.previous()
            else if (event.button === Qt.ForwardButton || event.button === Qt.RightButton)
                root.player.next()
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
            enableAnimation: false

            Icon {
                anchors.centerIn: parent
                name: root.playing ? "pause" : "music_note"
                size: Tokens.barResourceIconSize
                fill: 1
                color: Theme.c.m3onSecondaryContainer
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.rightMargin: rowLayout.spacing
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.trackText
            color: Theme.c.colOnLayer1
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        }
    }
}
