import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock second hand (dots SecondHand, D-201); shown only when "Second
// precision" (Settings → General → Time) is on. Rotation animates only when
// "Constantly rotate" is enabled (animating every second is expensive).
Item {
    id: root

    property int clockSecond: 0
    property real handWidth: 2
    property real handLength: 95
    property real dotSize: 20
    property string style: "dot"
    property string color: Theme.c.colSecondary

    anchors.fill: parent
    rotation: (360 / 60 * clockSecond) + 90

    Behavior on rotation {
        enabled: ShellSettings.bgCookieConstantlyRotate
        RotationAnimation {
            direction: RotationAnimation.Clockwise
            duration: 1000
            easing.type: Easing.InOutQuad
        }
    }

    Rectangle {
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: 10 + (root.style === "dot" ? root.dotSize : 0)
        }
        implicitWidth: root.style === "dot" ? root.dotSize : root.handLength
        implicitHeight: root.style === "dot" ? root.dotSize : root.handWidth
        radius: Math.min(width, height) / 2
        color: root.color

        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
    }

    FadeLoader {
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        shown: root.style === "classic"
        sourceComponent: Rectangle {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                leftMargin: 40
            }
            implicitWidth: 14
            implicitHeight: implicitWidth
            color: root.color
            radius: Tokens.radiusSmall
        }
    }
}
