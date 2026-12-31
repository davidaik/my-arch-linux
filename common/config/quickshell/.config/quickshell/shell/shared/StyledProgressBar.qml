import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material 3 progress bar — dots-hyprland StyledProgressBar (D-175, D-219).
// 4 px bar, primary fill, secondary-container remainder separated by a 4 px
// gap and a 4 px stop dot at the right end; optional animated wavy fill.
ProgressBar {
    id: root

    property real valueBarWidth: 120
    property real valueBarHeight: Tokens.progressBarHeight
    property real valueBarGap: Tokens.progressBarGap
    property color highlightColor: Theme.c.colPrimary
    property color trackColor: Theme.c.m3secondaryContainer
    property bool wavy: false
    property bool animateWave: true
    property real waveAmplitudeMultiplier: wavy ? 0.5 : 0
    property real waveFrequency: 6
    property real waveFps: 60

    Behavior on waveAmplitudeMultiplier {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
    Behavior on value {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }

    background: Item {
        implicitHeight: root.valueBarHeight
        implicitWidth: root.valueBarWidth
    }

    contentItem: Item {
        id: contentItem
        anchors.fill: parent

        Loader {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            active: root.wavy
            sourceComponent: WavyLine {
                id: wavyFill
                frequency: root.waveFrequency
                color: root.highlightColor
                amplitudeMultiplier: root.wavy ? 0.5 : 0
                height: contentItem.height * 6
                width: contentItem.width * root.visualPosition
                lineWidth: contentItem.height
                fullLength: root.width
                Connections {
                    target: root
                    function onValueChanged() { wavyFill.requestPaint() }
                    function onHighlightColorChanged() { wavyFill.requestPaint() }
                }
                FrameAnimation {
                    running: root.animateWave
                    onTriggered: wavyFill.requestPaint()
                }
            }
        }

        Loader {
            active: !root.wavy
            sourceComponent: Rectangle {
                anchors.left: parent.left
                width: contentItem.width * root.visualPosition
                height: contentItem.height
                radius: height / 2
                color: root.highlightColor
            }
        }

        Rectangle {
            anchors.right: parent.right
            width: Math.max(0,
                (1 - root.visualPosition) * parent.width - root.valueBarGap)
            height: parent.height
            radius: height / 2
            color: root.trackColor
        }

        Rectangle {
            anchors.right: parent.right
            width: root.valueBarGap
            height: root.valueBarGap
            radius: height / 2
            color: root.highlightColor
        }
    }
}
