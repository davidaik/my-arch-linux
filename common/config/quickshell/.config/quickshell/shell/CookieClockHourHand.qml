import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock hour hand (dots HourHand, D-201).
Item {
    id: root

    property int clockHour: 0
    property int clockMinute: 0
    property real handLength: 72
    property real handWidth: 20
    property string style: "fill"
    property string color: Theme.c.colPrimary

    anchors.fill: parent
    rotation: -90 + (360 / 12) * (root.clockHour + root.clockMinute / 60)

    Behavior on rotation {
        RotationAnimation {
            direction: RotationAnimation.Clockwise
            duration: Theme.motion(300)
            easing.type: Easing.OutCubic
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: (parent.width - root.handWidth) / 2 - 15 * (root.style === "classic" ? 1 : 0)
        width: root.handLength
        height: root.style === "classic" ? 8 : root.handWidth
        radius: root.style === "classic" ? 2 : root.handWidth / 2
        color: root.style === "hollow" ? "transparent" : root.color
        border.color: root.color
        border.width: 4

        Behavior on x {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
    }
}
