import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Media controls card (MEDIA-1…4, D-35, D-308; 160 px tall per D-46): cover in
// a cookie shape, title, artist and album, wavy progress that flattens while
// paused, connected previous / play-pause / next buttons, and a dismiss button.
// MediaSession decides which player is shown and whether the card is visible;
// the bar module (MediaBar.qml) shows the compact form.
Rectangle {
    id: root

    readonly property var player: MediaSession.player
    readonly property bool playing: player !== null && player.isPlaying
    readonly property real length: player ? player.length : 0
    readonly property real progress: length > 0
        ? Math.max(0, Math.min(1, player.position / length)) : 0
    readonly property string subtitle: {
        if (!player)
            return ""
        const artist = player.trackArtist || "Unknown Artist"
        return player.trackAlbum ? artist + " • " + player.trackAlbum : artist
    }

    implicitWidth: Tokens.mediaWidth
    implicitHeight: Tokens.mediaHeight
    radius: Tokens.controlPanelRadius
    color: Theme.c.colSecondaryContainer

    function fmtTime(seconds) {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00"
        const s = Math.floor(seconds)
        const r = s % 60
        return Math.floor(s / 60) + ":" + (r < 10 ? "0" : "") + r
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.playing
        onTriggered: root.player.positionChanged()
    }

    component TransportButton: MorphButton {
        id: transport
        property string icon: ""
        height: Tokens.controlMediaButtonHeight
        pressedRadius: Tokens.controlRadiusPressed
        opacity: enabled ? 1 : 0.45
        color: Theme.c.colLayer1Base
        contentColor: Theme.c.colOnLayer2

        Behavior on width {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        Icon {
            anchors.centerIn: parent
            name: transport.icon
            size: Tokens.iconSizeLarge
            fill: 1
            color: transport.contentColor
        }
    }

    component TimeText: Text {
        color: Theme.c.colOnSecondaryContainer
        font.family: Tokens.fontNumbers
        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
        textFormat: Text.PlainText
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Tokens.gapLarge
        spacing: Tokens.gapLarge

        // Cover
        Item {
            Layout.preferredWidth: Tokens.controlMediaCoverSize
            Layout.preferredHeight: Tokens.controlMediaCoverSize

            MaterialShape {
                id: coverShape
                anchors.fill: parent
                shape: MaterialShape.Shape.Cookie9Sided
                color: Theme.c.colTertiary
                layer.enabled: true
            }
            Icon {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                name: "music_note"
                size: 44
                fill: 1
                color: Theme.c.colOnTertiary
            }
            Image {
                id: cover
                anchors.fill: parent
                visible: false
                source: root.player && root.player.trackArtUrl
                    ? root.player.trackArtUrl : ""
                sourceSize.width: Tokens.controlMediaCoverSize * 2
                sourceSize.height: Tokens.controlMediaCoverSize * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MultiEffect {
                anchors.fill: parent
                visible: cover.status === Image.Ready
                source: cover
                maskEnabled: true
                maskSource: coverShape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }

        Column {
            id: details
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.gapTiny * 2

            Text {
                width: parent.width - Tokens.controlMediaCloseSize
                text: root.player ? (root.player.trackTitle || "Unknown Title")
                    : ""
                elide: Text.ElideRight
                color: Theme.c.colOnSecondaryContainer
                font.family: Tokens.fontTitle
                font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightStrong)
                textFormat: Text.PlainText
            }
            Text {
                width: parent.width - Tokens.controlMediaCloseSize
                text: root.subtitle
                elide: Text.ElideRight
                color: Theme.c.colOnSecondaryContainer
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightBody)
                textFormat: Text.PlainText
            }

            RowLayout {
                width: parent.width
                spacing: Tokens.controlPanelGap

                TimeText { text: root.fmtTime(root.player ? root.player.position : 0) }
                StyledProgressBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Tokens.progressBarHeight
                    value: root.progress
                    wavy: root.playing
                    animateWave: root.visible && !Theme.reduceMotion
                    trackColor: Tokens.mix(Theme.c.m3onSecondaryContainer,
                        Theme.c.m3secondaryContainer, 0.3)
                }
                TimeText { text: root.fmtTime(root.length) }
            }

            Row {
                id: transportRow
                width: parent.width
                topPadding: Tokens.gapTiny
                spacing: Tokens.controlConnectedGap * 2

                // Side : play : side = 1 : 1.7 : 1; the pressed button grows
                // and the others give way.
                readonly property real unit: (width - spacing * 2) / 3.7
                readonly property real grow: Tokens.controlMediaButtonGrow
                function widthOf(base, self, other1, other2) {
                    return base + (self ? grow
                        : (other1 || other2 ? -grow / 2 : 0))
                }

                TransportButton {
                    id: previousButton
                    width: transportRow.widthOf(transportRow.unit, pressed,
                        playButton.pressed, nextButton.pressed)
                    icon: "skip_previous"
                    rightRadius: Tokens.controlRadiusInner
                    enabled: root.player !== null && root.player.canGoPrevious
                    onClicked: root.player.previous()
                }
                TransportButton {
                    id: playButton
                    width: transportRow.widthOf(transportRow.unit * 1.7, pressed,
                        previousButton.pressed, nextButton.pressed)
                    icon: root.playing ? "pause" : "play_arrow"
                    leftRadius: root.playing ? Tokens.controlMediaPlayRadius
                        : height / 2
                    color: Theme.c.colPrimary
                    contentColor: Theme.c.colOnPrimary
                    enabled: root.player !== null && root.player.canTogglePlaying
                    onClicked: root.player.togglePlaying()
                }
                TransportButton {
                    id: nextButton
                    width: transportRow.widthOf(transportRow.unit, pressed,
                        previousButton.pressed, playButton.pressed)
                    icon: "skip_next"
                    leftRadius: Tokens.controlRadiusInner
                    rightRadius: height / 2
                    enabled: root.player !== null && root.player.canGoNext
                    onClicked: root.player.next()
                }
            }
        }
    }

    // Dismiss: hides the card until playback starts again (MediaSession).
    // Playback itself is left alone.
    MorphButton {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Tokens.gapMedium
        width: Tokens.controlMediaCloseSize
        height: width
        color: "transparent"
        contentColor: Theme.c.colOnSecondaryContainer
        onClicked: MediaSession.dismiss()

        Icon {
            anchors.centerIn: parent
            name: "close"
            size: Tokens.iconSize
            color: Theme.c.colOnSecondaryContainer
        }
    }
}
