import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Circumferential date text (dots RotatingDate, D-201): the date characters
// sit on a circle around the clock and rotate with the second hand when
// second precision is on.
Item {
    id: root

    property string dateText: ""
    property string style: "border"
    property color color: Theme.c.colOnSecondaryContainer
    property int clockSecond: 0
    property real angleStep: 12 * Math.PI / 180
    property real radius: style === "border" ? width * 0.39 : 0

    rotation: {
        if (!ShellSettings.secondPrecision)
            return 0
        return (360 / 60 * root.clockSecond) + 180
            - (root.angleStep / Math.PI * 180 * root.dateText.length) / 2
    }

    Repeater {
        model: root.dateText.length

        delegate: Text {
            required property int index
            property real angle: index * root.angleStep - Math.PI / 2

            x: root.width / 2 + root.radius * Math.cos(angle) - width / 2
            y: root.height / 2 + root.radius * Math.sin(angle) - height / 2
            rotation: angle * 180 / Math.PI + 90
            text: root.dateText.charAt(index)
            color: root.color
            renderType: Text.NativeRendering
            textFormat: Text.PlainText
            font {
                family: Tokens.fontTitle
                pixelSize: Theme.fs(30)
            }
        }
    }
}
