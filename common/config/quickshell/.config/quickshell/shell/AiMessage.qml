import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens
import "AiMarkdown.js" as Markdown

// One AI chat message: header (avatar, role/provider name, controls), content
// blocks rendered from Markdown, attached file, annotations and search queries
// (dots-hyprland aiChat/AiMessage.qml, D-215).
Rectangle {
    id: root

    property int messageIndex: 0
    property var messageData: null
    property bool renderMarkdown: true
    property bool editing: false
    property bool enableMouseSelection: false
    property string editText: ""

    readonly property string role: messageData ? String(messageData.role || "") : ""
    readonly property bool isAssistant: role === "assistant"
    readonly property bool isInterface: role === "interface"
    readonly property var modelInfo: isAssistant ? Ai.models[messageData.model] : null
    readonly property string displayName: isAssistant
        ? (modelInfo ? modelInfo.name : (messageData.model || "Assistant"))
        : (role === "user" ? (String(Quickshell.env("USER") || "") || "You") : "Interface")
    readonly property string modelIconName: (isAssistant && modelInfo && modelInfo.icon) ? modelInfo.icon : ""
    readonly property string roleGlyph: role === "user" ? "person"
        : (role === "interface" ? "settings" : (role === "assistant" ? "neurology" : "computer"))
    readonly property var messageBlocks: Markdown.splitMarkdownBlocks(
        (root.messageData ? String(root.messageData.content || "") : ""))

    readonly property real messagePadding: 7
    readonly property real contentSpacing: 3

    function saveMessage() {
        if (!root.editing || !root.messageData) return
        root.messageData.content = root.editText
        root.messageData.rawContent = root.editText
        root.editing = false
    }

    Keys.onPressed: (event) => {
        if (root.editing && (event.modifiers & Qt.ControlModifier)
                && event.key === Qt.Key_S) {
            root.saveMessage()
            event.accepted = true
        }
    }

    anchors.left: parent ? parent.left : undefined
    anchors.right: parent ? parent.right : undefined
    implicitHeight: columnLayout.implicitHeight + root.messagePadding * 2
    radius: Tokens.radiusNormal
    color: Theme.c.colLayer1

    ColumnLayout {
        id: columnLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.messagePadding
        spacing: root.contentSpacing

        Rectangle { // Header
            Layout.fillWidth: true
            implicitHeight: Math.max(headerRow.implicitHeight + 8, 34)
            radius: Tokens.radiusSmall
            color: Theme.c.colSecondaryContainer

            RowLayout {
                id: headerRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Tokens.gapMedium
                anchors.rightMargin: Tokens.gapSmall
                spacing: Tokens.gapSmall

                Item { // Avatar
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 22
                    implicitHeight: 22

                    BundledIcon {
                        anchors.centerIn: parent
                        visible: root.modelIconName !== ""
                        name: root.modelIconName
                        fallback: "spark-symbolic"
                        size: Tokens.iconSize
                        color: Theme.c.colOnSecondaryContainer
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: root.modelIconName === ""
                        name: root.roleGlyph
                        size: Tokens.iconSize
                        color: Theme.c.colOnSecondaryContainer
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: root.displayName
                    elide: Text.ElideRight
                    color: Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    textFormat: Text.PlainText
                }

                AiMessageControlButton { // Not visible to model
                    visible: root.isInterface
                    icon: "visibility_off"
                    tooltip: "Not visible to model"
                }

                AiMessageControlButton { // Regenerate
                    visible: root.isAssistant
                    icon: "refresh"
                    tooltip: "Regenerate"
                    onClicked: Ai.regenerate(root.messageIndex)
                }

                AiMessageControlButton { // Copy
                    id: copyButton
                    property bool copied: false
                    icon: copied ? "check" : "content_copy"
                    tooltip: "Copy"
                    onClicked: {
                        Quickshell.clipboardText = root.messageData?.content || ""
                        copyButton.copied = true
                        copyTimer.restart()
                    }
                    Timer {
                        id: copyTimer
                        interval: 1500
                        repeat: false
                        onTriggered: copyButton.copied = false
                    }
                }

                AiMessageControlButton { // Edit / save
                    enabled: root.messageData?.done ?? false
                    activated: root.editing
                    icon: root.editing ? "check" : "edit"
                    tooltip: root.editing ? "Save" : "Edit"
                    onClicked: {
                        if (root.editing) {
                            root.saveMessage()
                        } else {
                            root.editText = root.messageData?.content || ""
                            editArea.text = root.editText
                            root.editing = true
                        }
                    }
                }

                AiMessageControlButton { // Markdown source toggle
                    activated: !root.renderMarkdown
                    icon: "code"
                    tooltip: "View Markdown source"
                    onClicked: root.renderMarkdown = !root.renderMarkdown
                }

                AiMessageControlButton { // Delete
                    icon: "close"
                    tooltip: "Delete"
                    onClicked: Ai.removeMessage(root.messageIndex)
                }
            }
        }

        Loader { // Attached file
            Layout.fillWidth: true
            active: !!(root.messageData && root.messageData.localFilePath
                && String(root.messageData.localFilePath).length > 0)
            visible: active
            sourceComponent: AiAttachedFileIndicator {
                filePath: root.messageData ? root.messageData.localFilePath : ""
                canRemove: false
            }
        }

        FilledTextArea { // Markdown source editor
            id: editArea
            visible: root.editing
            Layout.fillWidth: true
            text: ""
            onTextChanged: {
                if (root.editing)
                    root.editText = text
            }
            Keys.onPressed: (event) => {
                if ((event.modifiers & Qt.ControlModifier)
                        && event.key === Qt.Key_S) {
                    root.saveMessage()
                    event.accepted = true
                }
            }
        }

        ColumnLayout { // Rendered blocks
            Layout.fillWidth: true
            spacing: 0
            visible: !root.editing && root.messageBlocks.length > 0

            Repeater {
                model: root.messageBlocks

                delegate: DelegateChooser {
                    id: blockChooser
                    role: "type"

                    DelegateChoice {
                        roleValue: "code"
                        AiMessageCodeBlock {
                            segmentContent: modelData.content
                            segmentLang: modelData.lang || ""
                            messageData: root.messageData
                            editing: root.editing
                            renderMarkdown: root.renderMarkdown
                            enableMouseSelection: root.enableMouseSelection
                        }
                    }
                    DelegateChoice {
                        roleValue: "think"
                        AiMessageThinkBlock {
                            segmentContent: modelData.content
                            completed: modelData.completed ?? false
                            messageData: root.messageData
                            editing: root.editing
                            renderMarkdown: root.renderMarkdown
                            enableMouseSelection: root.enableMouseSelection
                        }
                    }
                    DelegateChoice {
                        roleValue: "text"
                        AiMessageTextBlock {
                            segmentContent: modelData.content
                            messageData: root.messageData
                            editing: root.editing
                            renderMarkdown: root.renderMarkdown
                            enableMouseSelection: root.enableMouseSelection
                        }
                    }
                }
            }
        }

        Item { // Loading indicator while the first token has not arrived
            visible: !root.editing && root.messageBlocks.length === 0
                && root.messageData && !root.messageData.done
            Layout.fillWidth: true
            implicitHeight: visible ? loadingIndicator.implicitHeight : 0

            AiLoadingIndicator {
                id: loadingIndicator
                anchors.centerIn: parent
                loading: parent.visible
            }
        }

        Flow { // Annotations (grounding sources)
            visible: (root.messageData?.annotationSources?.length || 0) > 0
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Repeater {
                model: root.messageData?.annotationSources || []
                delegate: AiAnnotationSourceButton {
                    required property var modelData
                    displayText: modelData.text || ""
                    url: modelData.url || ""
                }
            }
        }

        Flow { // Search queries
            visible: (root.messageData?.searchQueries?.length || 0) > 0
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Repeater {
                model: root.messageData?.searchQueries || []
                delegate: AiSearchQueryButton {
                    required property var modelData
                    query: String(modelData)
                }
            }
        }
    }
}
