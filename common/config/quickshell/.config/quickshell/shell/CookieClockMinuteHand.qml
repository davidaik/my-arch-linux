import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock minute hand (dots MinuteHand, D-201).
Item {
    id: root

    property int clockMinute: 0
    property string style: "medium"
    property real handLength: 95
    readonly property real handWidth: style === "bold" ? 20
        : (style === "medium" ? 12 : (style === "thin" ? 5 : 5))
    property string color: Theme.c.colTertiary

    anchors.fill: parent
    rotation: -90 + (360 / 60) * root.clockMinute

    Behavior on rotation {
        RotationAnimation {
            direction: RotationAnimation.Clockwise
            duration: Theme.motion(300)
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: {
            var position = parent.width / 2 - root.handWidth / 2
            if (root.style === "classic")
                position -= 15
            return position
        }
        width: root.handLength
        height: root.handWidth
        radius: root.style === "classic" ? 2 : root.handWidth / 2
        color: root.color

        Behavior on height {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on x {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
    }
}
