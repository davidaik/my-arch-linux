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
                text: root.segmentLang || "plain"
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
