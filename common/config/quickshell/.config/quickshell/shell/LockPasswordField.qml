import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Masked password input of the lock screen designs (IDLE-4, D-180, D-336): the
// placeholder or error text, an invisible TextInput and the Material-shape
// characters. The typed text lives in the LockContext of `surface`.
Item {
    id: root

    required property var surface
    property real fontSize: Theme.fs(Tokens.fontSizeSmall)
    property real dotSize: 18
    property real dotSpacing: 2
    property var dotColors: [Theme.c.colOnLayer1]

    function takeFocus() {
        if (!surface.preview)
            field.forceActiveFocus()
    }

    Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.surface.context.currentText.length === 0
        text: root.surface.placeholderText()
        elide: Text.ElideRight
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Tokens.fontSizeSmallie
        color: root.surface.context.showFailure ? Theme.c.colError : Theme.c.colSubtext
        font.family: Tokens.fontMain
        font.pixelSize: root.fontSize
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    TextInput {
        id: field
        anchors.fill: parent
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        // The real characters are drawn by PasswordDots as material shapes; the
        // TextInput itself stays invisible (masked, IDLE-4). Its native blinking
        // caret is suppressed too — it sat at the text start while PasswordDots
        // drew its own caret after the last shape (misaligned, D-180).
        echoMode: TextInput.Password
        passwordCharacter: "●"
        // Material-shape dots draw the characters when enabled; otherwise show
        // the native password glyphs (colOnLayer1) and caret (dots LockSurface
        // materialShapeChars).
        color: ShellSettings.lockMaterialShapeChars ? "transparent" : Theme.c.colOnLayer1
        cursorVisible: !ShellSettings.lockMaterialShapeChars
        selectionColor: Theme.c.colSecondaryContainer
        selectedTextColor: ShellSettings.lockMaterialShapeChars
            ? "transparent" : Theme.c.colOnSecondaryContainer
        enabled: !root.surface.context.unlockInProgress
        inputMethodHints: Qt.ImhSensitiveData
        font.family: Tokens.fontMain
        font.pixelSize: root.fontSize
        onTextChanged: if (text !== root.surface.context.currentText)
            root.surface.context.currentText = text
        onAccepted: root.surface.context.tryUnlock()
        Keys.onEscapePressed: event => {
            root.surface.context.clearText()
            event.accepted = true
        }
    }

    PasswordDots {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: implicitHeight
        visible: root.surface.context.currentText.length > 0
            && ShellSettings.lockMaterialShapeChars
        length: root.surface.context.currentText.length
        dotSize: root.dotSize
        dotSpacing: root.dotSpacing
        colors: root.dotColors
        showCaret: !root.surface.preview
    }

    Connections {
        target: root.surface.context
        ignoreUnknownSignals: true

        function onCurrentTextChanged() {
            if (field.text !== root.surface.context.currentText)
                field.text = root.surface.context.currentText
        }
        function onShouldReFocus() {
            root.takeFocus()
        }
    }

    Component.onCompleted: {
        field.text = surface.context.currentText
        takeFocus()
    }
}
