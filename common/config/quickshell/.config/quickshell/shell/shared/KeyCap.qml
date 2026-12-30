import QtQuick
import "Tokens.js" as Tokens

// Keyboard keycap (dots-hyprland KeyboardKey, D-195): used beside button
// labels (e.g. Settings → Quick → Choose file) to show the bound shortcut.
// A 1 px outline with a 2 px heavier bottom edge and the surfaceContainerLow
// face, monospace smaller text in colOnSecondaryContainer.
Rectangle {
    id: root

    property string key: ""
    property real horizontalPadding: 5
    property real verticalPadding: 1
    property real borderWidth: 1
    property real extraBottomBorderWidth: 2
    property color borderColor: Theme.c.colOnSecondaryContainer
    property real borderRadius: 5
    property real pixelSize: Tokens.fontSizeSmaller
    property color keyColor: Theme.c.colSurfaceContainerLow
    property color textColor: Theme.c.colOnSecondaryContainer

    implicitWidth: keyFace.implicitWidth + borderWidth * 2
    implicitHeight: keyFace.implicitHeight + borderWidth * 2 + extraBottomBorderWidth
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
        radius: Math.max(0, root.borderRadius - root.borderWidth)

        Text {
            id: keyText
            anchors.centerIn: parent
            text: root.key
            color: root.textColor
            font.family: Tokens.fontMono
            font.pixelSize: Theme.fs(root.pixelSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
