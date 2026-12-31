import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Code block of an AI message with language label, copy/save controls and the
// Approve/Reject row for a pending `run_shell_command` request (dots-hyprland
// aiChat/MessageCodeBlock.qml, D-215; syntax highlighting omitted).
ColumnLayout {
    id: root

    property string segmentContent: ""
    property string segmentLang: ""
    property bool renderMarkdown: true
    property bool editing: false
    property bool enableMouseSelection: false
    property var messageData: {}
    property bool isCommandRequest: segmentLang === "command"

    readonly property string displayLang: isCommandRequest ? "bash"
        : (root.segmentLang || "plain")
    readonly property string home: String(Quickshell.env("HOME") || "")

    Layout.fillWidth: true
    spacing: Tokens.gapTiny

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    Rectangle { // Header
        Layout.fillWidth: true
        radius: Tokens.radiusSmall
        color: Theme.c.colSurfaceContainerHighest
        implicitHeight: headerRow.implicitHeight + Tokens.gapSmall * 2

        RowLayout {
            id: headerRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Tokens.gapSmall
            anchors.rightMargin: Tokens.gapSmall
            spacing: Tokens.gapSmall

            Text {
                Layout.leftMargin: Tokens.gapSmall
                text: root.displayLang
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightTitle
                textFormat: Text.PlainText
            }
            Item { Layout.fillWidth: true }
            AiMessageControlButton {
                icon: "content_copy"
                tooltip: "Copy code"
                onClicked: Quickshell.clipboardText = root.segmentContent
            }
            AiMessageControlButton {
                icon: "save"
                tooltip: "Save to Downloads"
                onClicked: {
                    const path = root.home + "/Downloads/code." + (root.segmentLang || "txt")
                    Quickshell.execDetached(["bash", "-c",
                        "mkdir -p " + root.shellQuote(root.home + "/Downloads")
                            + " && echo " + root.shellQuote(root.segmentContent)
                            + " > " + root.shellQuote(path)])
                    Quickshell.execDetached(["notify-send", "Code saved to file",
                        "Saved to " + path, "-a", "Shell"])
                }
            }
        }
    }

    RowLayout { // Line numbers and code (dots MessageCodeBlock)
        Layout.fillWidth: true
        spacing: Tokens.gapTiny

        Rectangle { // Line numbers
            id: lineNumberBackground
            Layout.fillHeight: true
            implicitWidth: 40
            implicitHeight: lineNumberColumn.implicitHeight + Tokens.gapSmall * 2
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2

            ColumnLayout {
                id: lineNumberColumn
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: Tokens.gapSmall
                    leftMargin: Tokens.gapTiny
                    rightMargin: Tokens.gapSmall
                }
                spacing: 0

                Repeater {
                    model: codeText.text.split("\n").length

                    Text {
                        required property int index
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: index + 1
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        Rectangle { // Code body
            Layout.fillWidth: true
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2
            implicitHeight: codeScroll.implicitHeight + Tokens.gapSmall * 2
            clip: true

            ScrollView {
                id: codeScroll
                anchors.fill: parent
                anchors.margins: Tokens.gapTiny
                clip: true
                ScrollBar.vertical.policy: ScrollBar.AlwaysOff
                ScrollBar.horizontal.policy: ScrollBar.AsNeeded

                TextArea {
                    id: codeText
                    readOnly: !root.editing
                    selectByMouse: root.enableMouseSelection || root.editing
                    renderType: Text.NativeRendering
                    font.family: Tokens.fontMono
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.hintingPreference: Font.PreferNoHinting
                    color: root.messageData?.thinking ? Theme.c.colSubtext : Theme.c.colOnLayer1
                    selectionColor: Theme.c.colSecondaryContainer
                    selectedTextColor: Theme.c.colOnSecondaryContainer
                    wrapMode: TextEdit.NoWrap
                    padding: Tokens.gapSmall
                    background: null
                    text: root.segmentContent
                    onTextChanged: {
                        if (!root.editing) return
                        root.segmentContent = text
                    }
                    implicitHeight: contentHeight + padding * 2
                    implicitWidth: contentWidth + padding * 2

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Tab) {
                            const cursor = codeText.cursorPosition
                            codeText.insert(cursor, "    ")
                            codeText.cursorPosition = cursor + 4
                            event.accepted = true
                        } else if ((event.key === Qt.Key_C)
                                && event.modifiers === Qt.ControlModifier) {
                            codeText.copy()
                            event.accepted = true
                        }
                    }
                }
            }
        }
    }

    Loader { // Approve / reject a pending shell command
        active: root.isCommandRequest && root.messageData.functionPending
        visible: active
        Layout.fillWidth: true

        sourceComponent: RowLayout {
            spacing: Tokens.gapSmall

            Item { Layout.fillWidth: true }
            ConfigButton {
                icon: "close"
                text: "Reject"
                onClicked: Ai.rejectCommand(root.messageData)
            }
            ConfigButton {
                icon: "check"
                text: "Approve"
                onClicked: Ai.approveCommand(root.messageData)
            }
        }
    }
}
