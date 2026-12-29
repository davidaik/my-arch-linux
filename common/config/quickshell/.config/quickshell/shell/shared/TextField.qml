import QtQuick
import "Tokens.js" as Tokens

// Shared text input (Wi-Fi password prompt, settings search, timezone field —
// Phase 7, D-127/D-134). Touch-sized 44 px row, layer 2 surface, focus ring
// from the design tokens. Controlled use: bind `text`, react to `accepted()`
// (Enter) and `edited()`; call `takeFocus()` when the prompt opens.
Rectangle {
    id: root

    property alias text: input.text
    property alias echoMode: input.echoMode
    property string placeholder: ""
    property bool readOnly: false

    signal accepted()
    signal edited()
    signal escapePressed()

    function takeFocus() {
        input.forceActiveFocus()
    }

    implicitHeight: Tokens.touchTarget
    implicitWidth: Tokens.searchWidth
    radius: Tokens.radiusSmall
    color: Theme.c.colLayer2
    border.width: input.activeFocus ? 2 : Tokens.borderWidth
    border.color: input.activeFocus ? Theme.c.colPrimary : Theme.c.colLayer2Border

    Behavior on border.color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Tokens.gapMedium
        anchors.rightMargin: Tokens.gapMedium
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.c.colOnLayer2
        selectionColor: Theme.c.colPrimary
        selectedTextColor: Theme.c.colOnPrimary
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
        anchors.leftMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        text: root.placeholder
        color: Theme.c.colSubtext
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }
}
