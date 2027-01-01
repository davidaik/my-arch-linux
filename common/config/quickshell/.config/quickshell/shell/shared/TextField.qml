import QtQuick
import "Tokens.js" as Tokens

// Outlined text input of the Wi-Fi password prompt (WIFI-3, D-127, D-340).
// Controls declared as children sit inside the field at its end. Controlled
// use: bind `text`, react to `accepted()` (Enter) and `edited()`; call
// `takeFocus()` when the prompt opens.
Rectangle {
    id: root

    property alias text: input.text
    property alias echoMode: input.echoMode
    property alias inputFocused: input.activeFocus
    property string placeholder: ""
    property bool readOnly: false
    property bool error: false
    // Without an outline, like the other fields of the Settings window (D-341).
    property bool filled: false
    default property alias trailing: trailingSlot.data

    signal accepted()
    signal edited()
    signal escapePressed()

    function takeFocus() {
        input.forceActiveFocus()
    }

    implicitHeight: filled ? Tokens.settingsActionHeight : Tokens.panelFieldHeight
    implicitWidth: Tokens.searchWidth
    radius: filled ? Tokens.settingsFieldRadius : Tokens.panelFieldRadius
    color: filled ? Theme.c.colSettingsField : Theme.c.colLayer1Base
    border.width: input.activeFocus ? 2 : filled ? 0 : Tokens.borderWidth
    border.color: error ? Theme.c.colError
        : input.activeFocus ? Theme.c.colPrimary : Theme.c.colOutline

    Behavior on border.color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    TextInput {
        id: input

        anchors.left: parent.left
        anchors.right: trailingSlot.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.gapLarge
        anchors.rightMargin: Tokens.gapSmall
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.c.colOnSurface
        selectionColor: Theme.c.colPrimary
        selectedTextColor: Theme.c.colOnPrimary
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
        font.weight: Tokens.weightBody
        clip: true
        readOnly: root.readOnly
        selectByMouse: true
        activeFocusOnTab: true
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.escapePressed()
        onTextEdited: root.edited()
    }

    Text {
        visible: input.text.length === 0
        anchors.fill: input
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.placeholder
        color: Theme.c.colOnSurfaceVariant
        font: input.font
        textFormat: Text.PlainText
    }

    Row {
        id: trailingSlot
        anchors.right: parent.right
        anchors.rightMargin: (root.height - height) / 2
        anchors.verticalCenter: parent.verticalCenter
    }
}
