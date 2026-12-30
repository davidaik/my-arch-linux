import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock date in a small rounded rectangle on the clock's right side
// (dots RectangleDate, D-201).
Rectangle {
    id: root

    property string dayText: ""
    property string color: Theme.c.colSecondaryContainerHover
    property color textColor: Theme.c.colOnSecondaryContainer

    radius: Tokens.radiusSmall

    Text {
        anchors.centerIn: parent
        text: root.dayText
        color: root.textColor
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        font {
            family: Tokens.fontExpressive
            pixelSize: Theme.fs(20)
            weight: 1000
        }
    }
}
