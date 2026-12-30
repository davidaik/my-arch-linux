import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "shared"
import "shared/Tokens.js" as Tokens

// Media controls card (MEDIA-1…4, D-35; 440 × 160 px per D-46): title, artist,
// album art, playback progress and previous/play-pause/next. Shared by the
// control center card (Phase 7) and usable standalone; the bar module
// (MediaBar.qml) shows the compact form of the same state.
Rectangle {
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

    implicitWidth: Tokens.mediaWidth
    implicitHeight: Tokens.mediaHeight
    radius: Tokens.radiusNormal
    color: Theme.c.colLayer1
    border.width: Tokens.borderWidth
    border.color: Theme.c.colLayer1Border

    function fmtTime(seconds) {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00"
        var s = Math.floor(seconds)
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.hasPlayer && root.activePlayer.isPlaying
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionChanged)
                root.activePlayer.positionChanged()
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: Tokens.gapLarge

        RowLayout {
            id: cardRow
            anchors.fill: parent
            spacing: Tokens.gapLarge
            visible: root.hasPlayer

            Rectangle {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 96
                radius: Tokens.radiusSmall
                color: Theme.c.colLayer2
                clip: true

                Image {
                    id: cover
                    anchors.fill: parent
                    visible: root.hasPlayer && root.activePlayer.trackArtUrl !== ""
                    source: root.hasPlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !cover.visible
                    name: "music_note"
                    size: 40
                    color: Theme.c.colSubtext
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.gapSmall

                Text {
                    Layout.fillWidth: true
                    text: root.activePlayer.trackTitle || "Unknown Title"
                    elide: Text.ElideRight
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                Text {
                    Layout.fillWidth: true
                    text: root.activePlayer.trackArtist || "Unknown Artist"
                    elide: Text.ElideRight
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.activePlayer.trackAlbum !== ""
                    text: root.activePlayer.trackAlbum
                    elide: Text.ElideRight
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall

                    Text {
                        text: root.fmtTime(root.activePlayer.position)
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontNumbers
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                        textFormat: Text.PlainText
                    }

                    // Dots StyledProgressBar: primary fill, secondary-container
                    // remaining pill separated by a gap, stop dot at the end.
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Tokens.progressBarHeight

                        Rectangle {
                            anchors.left: parent.left
                            width: parent.width * root.progress
                            height: parent.height
                            radius: height / 2
                            color: Theme.c.colPrimary
                        }
                        Rectangle {
                            anchors.right: parent.right
                            width: Math.max(0, (1 - root.progress) * parent.width
                                - Tokens.progressBarGap)
                            height: parent.height
                            radius: height / 2
                            color: Theme.c.colSecondaryContainer
                        }
                        Rectangle {
                            anchors.right: parent.right
                            width: Tokens.progressBarDot
                            height: Tokens.progressBarDot
                            anchors.verticalCenter: parent.verticalCenter
                            radius: height / 2
                            color: Theme.c.colPrimary
                        }
                    }

                    Text {
                        text: root.fmtTime(root.activePlayer.length)
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontNumbers
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                        textFormat: Text.PlainText
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall

                    Item { Layout.fillWidth: true }

                    ShellButton {
                        icon: "skip_previous"
                        enabled: root.hasPlayer && root.activePlayer.canGoPrevious
                        onClicked: if (root.hasPlayer) root.activePlayer.previous()
                    }

                    // Dots PlayerControl play/pause: 44 px button, primary
                    // rounded square while playing / secondary-container pill
                    // when paused, 22 px filled symbol.
                    Rectangle {
                        id: playButton
                        readonly property bool playing: root.hasPlayer
                            && root.activePlayer.isPlaying
                        readonly property bool canToggle: root.hasPlayer
                            && root.activePlayer.canTogglePlaying
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        opacity: canToggle ? 1 : 0.45
                        radius: playing ? Tokens.radiusNormal : width / 2
                        color: {
                            if (playing) {
                                if (playMouse.pressed) return Theme.c.colPrimaryActive
                                if (playMouse.containsMouse) return Theme.c.colPrimaryHover
                                return Theme.c.colPrimary
                            }
                            if (playMouse.pressed) return Theme.c.colSecondaryContainerActive
                            if (playMouse.containsMouse) return Theme.c.colSecondaryContainerHover
                            return Theme.c.colSecondaryContainer
                        }

                        Behavior on radius {
                            NumberAnimation {
                                duration: Theme.motion(Tokens.durationFastSpatial)
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: playButton.playing ? "pause" : "play_arrow"
                            size: Tokens.fontSizeHuge
                            fill: 1
                            color: playButton.playing ? Theme.c.colOnPrimary
                                : Theme.c.colOnSecondaryContainer
                        }

                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            enabled: playButton.canToggle
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.hasPlayer)
                                root.activePlayer.togglePlaying()
                        }
                    }

                    ShellButton {
                        icon: "skip_next"
                        enabled: root.hasPlayer && root.activePlayer.canGoNext
                        onClicked: if (root.hasPlayer) root.activePlayer.next()
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        // Empty state (MEDIA-3)
        ColumnLayout {
            anchors.centerIn: parent
            visible: !root.hasPlayer
            spacing: Tokens.gapSmall

            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: "music_off"
                size: 32
                color: Theme.c.colSubtext
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "No media playing"
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }
}
