import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock time digits in the centre (dots TimeColumn, D-201). Hidden by
// the "Digits in the middle" switch; shrinks when the hour marks are on.
Column {
    id: root

    property var numbers: []
    property bool hourMarksEnabled: false
    property color color: Theme.c.colOnSecondaryContainer

    spacing: -16

    Repeater {
        model: root.numbers

        delegate: Text {
            required property string modelData

            readonly property bool isAmPm: !text.match(/\d{2}/i)
            readonly property real numberSizeWithoutGlow: isAmPm ? 26 : 68
            readonly property real numberSizeWithGlow: isAmPm ? 20 : 40
            readonly property real numberSize: root.hourMarksEnabled
                ? numberSizeWithGlow : numberSizeWithoutGlow

            text: String(modelData).padStart(2, "0")
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.color
            renderType: Text.NativeRendering
            textFormat: Text.PlainText
            font {
                family: Tokens.fontExpressive
                weight: Font.Bold
                pixelSize: Theme.fs(numberSize)
            }

            Behavior on font.pixelSize {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationResize)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
