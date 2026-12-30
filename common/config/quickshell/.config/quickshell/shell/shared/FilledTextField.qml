import QtQuick
import "Tokens.js" as Tokens

// Dots-hyprland Material 3 filled text field (settings forms, D-189):
// surface fill with 4 px top corners and a 1 px underline that turns primary
// on focus and outline on hover; 15 px main font, 16 px side padding.
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property bool readOnly: false
    property real fieldHeight: Tokens.settingsTextFieldHeight

    signal accepted()
    signal edited()
    signal escapePressed()

    function takeFocus() {
        input.forceActiveFocus()
    }

    implicitWidth: 240
    implicitHeight: fieldHeight
    topLeftRadius: Tokens.settingsTextFieldRadius
    topRightRadius: Tokens.settingsTextFieldRadius
    bottomLeftRadius: 0
    bottomRightRadius: 0
    color: Theme.c.colSurface

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Tokens.borderWidth
        color: input.activeFocus ? Theme.c.colPrimary
            : (fieldMouse.containsMouse ? Theme.c.colOutline : Theme.c.colOutlineVariant)
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: Tokens.gapLarge
        anchors.rightMargin: Tokens.gapLarge
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.c.colOnSurface
        selectionColor: Theme.c.colSecondaryContainer
        selectedTextColor: Theme.c.colOnSecondaryContainer
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        clip: true
        readOnly: root.readOnly
        selectByMouse: true
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.escapePressed()
        onTextEdited: root.edited()
    }

    Text {
        visible: input.text.length === 0
        anchors.left: parent.left
        anchors.leftMargin: Tokens.gapLarge
        anchors.verticalCenter: parent.verticalCenter
        text: root.placeholder
        color: Theme.c.colSubtext
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    MouseArea {
        id: fieldMouse
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
    }
}
