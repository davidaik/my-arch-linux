import QtQuick
import QtQuick.Controls
import "shared"
import "shared/Tokens.js" as Tokens

// Rounded text field of the Settings rows (D-316). Long text wraps; Enter
// only adds a line when `multiline` is set. `value` is copied into the field
// while it has no focus, so a setting that trims its value cannot change the
// text being typed.
TextArea {
    id: field

    property bool multiline: false

    property string value: ""

    signal edited(string value)
    signal accepted()

    Component.onCompleted: text = value
    onValueChanged: if (!activeFocus) text = value
    onTextChanged: if (activeFocus && text !== value) edited(text)

    color: Theme.c.colOnSurface
    selectionColor: Theme.c.colPrimary
    selectedTextColor: Theme.c.colOnPrimary
    placeholderTextColor: Theme.c.colOnSurfaceVariant
    wrapMode: TextEdit.Wrap
    selectByMouse: true
    verticalAlignment: TextEdit.AlignVCenter
    leftPadding: Tokens.settingsItemPadX
    rightPadding: Tokens.settingsItemPadX
    topPadding: 12
    bottomPadding: 12
    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
    font.weight: Tokens.weightBody

    Keys.onPressed: (event) => {
        var enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
        if (enter && !field.multiline) {
            field.accepted()
            event.accepted = true
        } else if (event.key === Qt.Key_Tab && event.modifiers === Qt.NoModifier) {
            field.nextItemInFocusChain().forceActiveFocus()
            event.accepted = true
        }
    }

    background: Rectangle {
        implicitHeight: Tokens.settingsActionHeight
        radius: Tokens.settingsFieldRadius
        color: Theme.c.colSettingsField
        border.width: field.activeFocus ? 2 : (field.hovered ? 1 : 0)
        border.color: field.activeFocus ? Theme.c.colPrimary : Theme.c.colOutline
    }
}
