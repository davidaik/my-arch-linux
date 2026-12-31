import QtQuick
import "Tokens.js" as Tokens

// Keycap badge — dots-hyprland KeyboardKey (D-219).
Rectangle {
    id: root

    property string key: ""
    property real horizontalPadding: 6
    property real verticalPadding: 1
    property real borderWidth: Tokens.borderWidth
    property real extraBottomBorderWidth: 2
    property color borderColor: Theme.c.colOnLayer0
    property real borderRadius: 5
    property real pixelSize: Tokens.fontSizeSmaller
    property color keyColor: Theme.c.m3surfaceContainerLow

    implicitWidth: keyFace.implicitWidth + borderWidth * 2
    implicitHeight: keyFace.implicitHeight + borderWidth * 2
        + extraBottomBorderWidth
    radius: borderRadius
    color: borderColor

    Rectangle {
        id: keyFace
        anchors {
            fill: parent
            topMargin: root.borderWidth
            leftMargin: root.borderWidth
            rightMargin: root.borderWidth
            bottomMargin: root.extraBottomBorderWidth + root.borderWidth
        }
        implicitWidth: keyText.implicitWidth + root.horizontalPadding * 2
        implicitHeight: keyText.implicitHeight + root.verticalPadding * 2
        color: root.keyColor
        radius: root.borderRadius - root.borderWidth

        StyledText {
            id: keyText
            anchors.centerIn: parent
            font.family: Tokens.fontMono
            font.pixelSize: Theme.fs(root.pixelSize)
            text: root.key
        }
    }
}
