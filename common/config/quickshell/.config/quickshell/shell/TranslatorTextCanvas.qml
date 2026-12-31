import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland sidebarLeft/translator TextCanvas (D-214): colLayer2 card
// (radius normal) at least 150 px tall, with a 15 px-padded input TextArea or
// output Text, a status row with a character count for input, and action
// buttons supplied as default children.
Rectangle {
    id: canvas

    property bool isInput: true
    property string placeholderText: ""
    property string text: ""
    property alias inputTextArea: inputArea
    readonly property string displayedText: isInput
        ? (inputArea ? inputArea.text : "")
        : (canvas.text.length > 0 ? outputText.text : "")
    default property alias actionButtons: actionsRow.data
    Layout.fillWidth: true
    implicitHeight: Math.max(150, inputColumn.implicitHeight)
    color: Theme.c.colLayer2
    radius: Tokens.radiusNormal

    signal inputTextChanged()

    ColumnLayout {
        id: inputColumn
        anchors.fill: parent
        spacing: 0

        TextArea {
            id: inputArea
            visible: canvas.isInput
            Layout.fillWidth: true
            placeholderText: canvas.placeholderText
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            renderType: Text.NativeRendering
            selectedTextColor: Theme.c.colOnSecondaryContainer
            selectionColor: Theme.c.colSecondaryContainer
            placeholderTextColor: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            color: Theme.c.colOnLayer1
            padding: 15
            background: null
            onTextChanged: canvas.inputTextChanged()
        }

        Text {
            id: outputText
            visible: !canvas.isInput
            Layout.fillWidth: true
            padding: 15
            wrapMode: Text.Wrap
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            color: canvas.text.length > 0
                ? Theme.c.colOnLayer1 : Theme.c.colSubtext
            text: canvas.text.length > 0
                ? canvas.text : canvas.placeholderText
            textFormat: Text.PlainText
        }

        Item { Layout.fillHeight: true }

        RowLayout { // Status row
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 10

            Item {
                visible: canvas.isInput
                Layout.leftMargin: 10
                Layout.preferredWidth: charCount.implicitWidth
                Layout.preferredHeight: charCount.implicitHeight

                Text {
                    id: charCount
                    text: "%1 characters".arg(inputArea.text.length)
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
            Item { Layout.fillWidth: true }
            RowLayout {
                id: actionsRow
                spacing: 5
            }
        }
    }
}
