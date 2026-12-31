import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// AI chat tab of the left sidebar (dots-hyprland `ii` AiChat.qml, D-215).
// Message list with Markdown/code/think rendering, status row (API key,
// temperature, tokens), slash-command suggestions and the input area.
Item {
    id: root

    property real padding: 4
    property var inputField: messageInputField
    property string commandPrefix: "/"
    property var suggestionList: []
    property int suggestionIndex: 0

    function focusActiveItem() {
        if (root.inputField)
            root.inputField.forceActiveFocus()
    }

    onFocusChanged: (focus) => {
        if (focus && root.inputField)
            root.inputField.forceActiveFocus()
    }

    Keys.onPressed: (event) => {
        if (root.inputField)
            root.inputField.forceActiveFocus()
        if (event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageUp) {
                messageListView.contentY = Math.max(0, messageListView.contentY - messageListView.height / 2)
                event.accepted = true
            } else if (event.key === Qt.Key_PageDown) {
                messageListView.contentY = Math.min(
                    Math.max(0, messageListView.contentHeight - messageListView.height / 2),
                    messageListView.contentY + messageListView.height / 2)
                event.accepted = true
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_O) {
            Ai.clearMessages()
            event.accepted = true
        }
    }

    readonly property var allCommands: [
        {
            name: "attach",
            description: "Attach a file. Only works with Gemini.",
            execute: (args) => Ai.attachFile(args.join(" ").trim())
        },
        {
            name: "model",
            description: "Choose model",
            execute: (args) => Ai.setModel(args[0])
        },
        {
            name: "tool",
            description: "Set the tool to use for the model.",
            execute: (args) => {
                if (args.length === 0 || args[0] === "get") {
                    Ai.addMessage("Usage: " + root.commandPrefix + "tool TOOL_NAME", Ai.interfaceRole)
                } else if (Ai.setTool(args[0])) {
                    Ai.addMessage("Tool set to: " + args[0], Ai.interfaceRole)
                }
            }
        },
        {
            name: "prompt",
            description: "Set the system prompt for the model.",
            execute: (args) => {
                if (args.length === 0 || args[0] === "get") {
                    Ai.printPrompt()
                    return
                }
                Ai.loadPrompt(args.join(" ").trim())
            }
        },
        {
            name: "key",
            description: "Set API key",
            execute: (args) => {
                if (args[0] === "get")
                    Ai.printApiKey()
                else
                    Ai.setApiKey(args[0])
            }
        },
        {
            name: "save",
            description: "Save chat",
            execute: (args) => {
                const joined = args.join(" ").trim()
                if (joined.length === 0) {
                    Ai.addMessage("Usage: " + root.commandPrefix + "save CHAT_NAME", Ai.interfaceRole)
                    return
                }
                Ai.saveChat(joined)
            }
        },
        {
            name: "load",
            description: "Load chat",
            execute: (args) => {
                const joined = args.join(" ").trim()
                if (joined.length === 0) {
                    Ai.addMessage("Usage: " + root.commandPrefix + "load CHAT_NAME", Ai.interfaceRole)
                    return
                }
                Ai.loadChat(joined)
            }
        },
        {
            name: "clear",
            description: "Clear chat history",
            execute: () => Ai.clearMessages()
        },
        {
            name: "temp",
            description: "Set temperature (randomness) of the model. Values range between 0 and 2. Default is 0.5.",
            execute: (args) => {
                if (args.length === 0 || args[0] === "get")
                    Ai.printTemperature()
                else
                    Ai.setTemperature(parseFloat(args[0]))
            }
        },
    ]

    function baseName(path) {
        return String(path || "").split("/").pop()
    }

    function trimExt(path) {
        const b = root.baseName(path)
        const i = b.lastIndexOf(".")
        return i > 0 ? b.slice(0, i) : b
    }

    function updateSuggestions() {
        const text = messageInputField.text
        if (text.length === 0 || !text.startsWith(root.commandPrefix)) {
            root.suggestionList = []
            return
        }
        const parts = text.split(" ")
        const cmd = parts[0].substring(1)
        const query = (parts[1] || "").toLowerCase()
        let list = []
        if (parts.length >= 2 && cmd === "model") {
            list = Ai.modelList.filter(m => String(m).toLowerCase().includes(query))
                .map(m => ({
                    name: root.commandPrefix + "model " + m,
                    displayName: (Ai.models[m]?.name || m),
                    description: (Ai.models[m]?.description || "")
                }))
        } else if (parts.length >= 2 && cmd === "prompt") {
            list = Ai.promptFiles.filter(f => String(f).toLowerCase().includes(query))
                .map(f => ({
                    name: root.commandPrefix + "prompt " + f,
                    displayName: root.trimExt(f),
                    description: "Load prompt from " + f
                }))
        } else if (parts.length >= 2 && (cmd === "save" || cmd === "load")) {
            list = Ai.savedChats.filter(f => String(f).toLowerCase().includes(query))
                .map(f => {
                    const chatName = root.trimExt(f).trim()
                    return {
                        name: root.commandPrefix + cmd + " " + chatName,
                        displayName: chatName,
                        description: (cmd === "save" ? "Save chat to " : "Load chat from ") + f
                    }
                })
        } else if (parts.length >= 2 && cmd === "tool") {
            list = Ai.availableTools.filter(t => String(t).toLowerCase().includes(query))
                .map(t => ({
                    name: root.commandPrefix + "tool " + t,
                    displayName: t,
                    description: (Ai.toolDescriptions[t] || "")
                }))
        } else {
            list = root.allCommands.filter(c => c.name.startsWith(cmd))
                .map(c => ({
                    name: root.commandPrefix + c.name,
                    displayName: root.commandPrefix + c.name,
                    description: c.description
                }))
        }
        root.suggestionList = list.slice(0, 10)
        root.suggestionIndex = 0
    }

    function acceptSuggestion(name) {
        messageInputField.text = String(name) + " "
        messageInputField.cursorPosition = messageInputField.text.length
        messageInputField.forceActiveFocus()
    }

    function acceptSelectedSuggestion() {
        if (root.suggestionIndex >= 0 && root.suggestionIndex < root.suggestionList.length)
            root.acceptSuggestion(root.suggestionList[root.suggestionIndex].name)
    }

    function handleInput(inputText) {
        const trimmed = String(inputText || "").trim()
        if (trimmed.length === 0)
            return
        if (trimmed.startsWith(root.commandPrefix)) {
            const parts = trimmed.split(" ")
            const command = parts[0].substring(1)
            const args = parts.slice(1)
            const cmdObj = root.allCommands.find(cmd => cmd.name === command)
            if (cmdObj)
                cmdObj.execute(args)
            else
                Ai.addMessage(Translation.tr("Unknown command: ") + command, Ai.interfaceRole)
        } else {
            Ai.sendUserMessage(trimmed)
        }
        root.suggestionList = []
        messageListView.positionViewAtEnd()
    }

    function handleInputKeys(event) {
        if (event.key === Qt.Key_Tab) {
            root.acceptSelectedSuggestion()
            event.accepted = true
        } else if (event.key === Qt.Key_Up && root.suggestionList.length > 0) {
            root.suggestionIndex = Math.max(0, root.suggestionIndex - 1)
            event.accepted = true
        } else if (event.key === Qt.Key_Down && root.suggestionList.length > 0) {
            root.suggestionIndex = Math.min(root.suggestionList.length - 1, root.suggestionIndex + 1)
            event.accepted = true
        } else if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
            if (event.modifiers & Qt.ShiftModifier) {
                messageInputField.insert(messageInputField.cursorPosition, "\n")
                event.accepted = true
            } else {
                const inputText = messageInputField.text
                messageInputField.clear()
                root.handleInput(inputText)
                event.accepted = true
            }
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
            // Attach a copied file (file:// URI) instead of pasting its path.
            const clip = String(Quickshell.clipboardText || "").trim()
            if (clip.startsWith("file://")) {
                Ai.attachFile(decodeURIComponent(clip))
                event.accepted = true
            } else {
                event.accepted = false
            }
        } else if (event.key === Qt.Key_Escape) {
            if (Ai.pendingFilePath.length > 0) {
                Ai.attachFile("")
                event.accepted = true
            } else {
                event.accepted = false
            }
        }
    }

    ColumnLayout {
        id: columnLayout
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: root.padding

        // Status row (API key, temperature, token count)
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Rectangle {
                implicitHeight: 28
                implicitWidth: statusRow.implicitWidth + Tokens.gapLarge
                radius: Tokens.radiusFull
                color: Theme.c.colLayer1

                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: Tokens.gapSmall

                    Icon {
                        name: Ai.currentModelHasApiKey ? "key" : "key_off"
                        size: Tokens.fontSizeLarge
                        color: Theme.c.colSubtext
                    }
                    Rectangle {
                        implicitWidth: 4
                        implicitHeight: 4
                        radius: 2
                        color: Theme.c.colOutlineVariant
                    }
                    Icon {
                        name: "device_thermostat"
                        size: Tokens.fontSizeLarge
                        color: Theme.c.colSubtext
                    }
                    Text {
                        text: Number(Ai.temperature).toFixed(1)
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        textFormat: Text.PlainText
                    }
                    Rectangle {
                        visible: Ai.tokenCount.total > 0
                        implicitWidth: 4
                        implicitHeight: 4
                        radius: 2
                        color: Theme.c.colOutlineVariant
                    }
                    Icon {
                        visible: Ai.tokenCount.total > 0
                        name: "token"
                        size: Tokens.fontSizeLarge
                        color: Theme.c.colSubtext
                    }
                    Text {
                        visible: Ai.tokenCount.total > 0
                        text: String(Ai.tokenCount.total)
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        textFormat: Text.PlainText
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        // Messages
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: messageListView
                anchors.fill: parent
                clip: true
                spacing: 8
                model: Ai.messageIDs
                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }
                delegate: AiMessage {
                    messageIndex: index
                    messageData: Ai.messageByID[modelData]
                }
                onCountChanged: Qt.callLater(positionViewAtEnd)
            }

            Connections {
                target: Ai
                function onResponseFinished() {
                    messageListView.positionViewAtEnd()
                }
            }

            Column {
                anchors.centerIn: parent
                width: parent.width * 0.8
                spacing: Tokens.gapMedium
                visible: Ai.messageIDs.length === 0

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "neurology"
                    size: 48
                    color: Theme.c.colOutlineVariant
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Large language models"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: 'Type /key to get started with online models\nSet it with /key YOUR_API_KEY'
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    textFormat: Text.PlainText
                }
            }
        }

        // Slash-command suggestions
        Rectangle {
            visible: root.suggestionList.length > 0 && messageInputField.text.length > 0
            Layout.fillWidth: true
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2
            implicitHeight: suggestionColumn.implicitHeight + Tokens.gapSmall * 2

            ColumnLayout {
                id: suggestionColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.gapSmall
                spacing: 0

                Repeater {
                    model: root.suggestionList
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: suggestionRow.implicitHeight + Tokens.gapSmall
                        radius: Tokens.radiusVerySmall
                        color: index === root.suggestionIndex
                            ? Theme.c.colSecondaryContainer : "transparent"

                        RowLayout {
                            id: suggestionRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Tokens.gapSmall
                            anchors.rightMargin: Tokens.gapSmall
                            spacing: Tokens.gapSmall

                            Text {
                                text: modelData.displayName || modelData.name
                                color: index === root.suggestionIndex
                                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer1
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.description || ""
                                elide: Text.ElideRight
                                color: Theme.c.colSubtext
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                textFormat: Text.PlainText
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: {
                                if (containsMouse)
                                    root.suggestionIndex = index
                            }
                            onClicked: root.acceptSuggestion(modelData.name)
                        }
                    }
                }
            }
        }

        // Input area (no clip: the model/tool pill tooltips render above the
        // pill and must not be cut off by this surface; D-215).
        Rectangle {
            id: inputWrapper
            Layout.fillWidth: true
            radius: Tokens.radiusNormal - root.padding
            color: Theme.c.colLayer2
            implicitHeight: inputColumn.implicitHeight + Tokens.gapSmall * 2

            ColumnLayout {
                id: inputColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.gapSmall
                spacing: 4

                AiAttachedFileIndicator {
                    visible: Ai.pendingFilePath !== ""
                    Layout.fillWidth: true
                    filePath: Ai.pendingFilePath
                    onRemove: Ai.attachFile("")
                }

                RowLayout { // Input field and send button
                    Layout.fillWidth: true
                    spacing: 0

                    ScrollView {
                        id: inputScrollView
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(root.height * 0.4,
                            Math.max(40, messageInputField.implicitHeight))
                        clip: true
                        ScrollBar.vertical.policy: ScrollBar.AsNeeded

                        TextArea {
                            id: messageInputField
                            anchors.fill: parent
                            wrapMode: TextEdit.Wrap
                            padding: 10
                            color: activeFocus
                                ? Theme.c.colOnSurface : Theme.c.colOnLayer1
                            placeholderText: 'Message the model... "/" for commands'
                            placeholderTextColor: Theme.c.colSubtext
                            background: null
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            selectionColor: Theme.c.colSecondaryContainer
                            selectedTextColor: Theme.c.colOnSecondaryContainer
                            onTextChanged: root.updateSuggestions()
                            Keys.onPressed: event => root.handleInputKeys(event)
                        }
                    }

                    Rectangle { // Send button
                        Layout.alignment: Qt.AlignBottom
                        Layout.rightMargin: Tokens.gapSmall
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: Tokens.radiusSmall
                        color: messageInputField.text.length > 0
                            ? Theme.c.colPrimary : Theme.c.colLayer1
                        enabled: messageInputField.text.length > 0

                        Icon {
                            anchors.centerIn: parent
                            name: "arrow_upward"
                            size: Tokens.fontSizeHuge
                            color: messageInputField.text.length > 0
                                ? Theme.c.colOnPrimary : Theme.c.colOnLayer1Inactive
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: parent.enabled
                                ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                const inputText = messageInputField.text
                                messageInputField.clear()
                                root.handleInput(inputText)
                            }
                        }
                    }
                }

                RowLayout { // Model/tool indicators and command buttons
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall

                    Rectangle {
                        implicitHeight: 24
                        implicitWidth: modelIndicator.implicitWidth + Tokens.gapMedium * 2
                        radius: Tokens.radiusFull
                        color: Theme.c.colLayer1

                        RowLayout {
                            id: modelIndicator
                            anchors.centerIn: parent
                            spacing: Tokens.gapTiny

                            Icon {
                                name: "api"
                                size: Tokens.fontSizeSmall
                                color: Theme.c.colSubtext
                            }
                            Text {
                                text: Ai.getModel().name
                                color: Theme.c.colOnLayer1
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                textFormat: Text.PlainText
                            }
                        }

                        StyledToolTip {
                            text: "Current model: " + Ai.getModel().name
                                + "\nSet it with /model MODEL"
                            alternativeVisibleCondition: modelMouse.containsMouse
                        }
                        MouseArea {
                            id: modelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }

                    Rectangle {
                        implicitHeight: 24
                        implicitWidth: toolIndicator.implicitWidth + Tokens.gapMedium * 2
                        radius: Tokens.radiusFull
                        color: Theme.c.colLayer1

                        RowLayout {
                            id: toolIndicator
                            anchors.centerIn: parent
                            spacing: Tokens.gapTiny

                            Icon {
                                name: "build"
                                size: Tokens.fontSizeSmall
                                color: Theme.c.colSubtext
                            }
                            Text {
                                text: Ai.currentTool.charAt(0).toUpperCase() + Ai.currentTool.slice(1)
                                color: Theme.c.colOnLayer1
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                textFormat: Text.PlainText
                            }
                        }

                        StyledToolTip {
                            text: "Current tool: " + Ai.currentTool
                                + "\nSet it with /tool TOOL"
                            alternativeVisibleCondition: toolMouse.containsMouse
                        }
                        MouseArea {
                            id: toolMouse
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitHeight: 24
                        implicitWidth: clearText.implicitWidth + Tokens.gapMedium * 2
                        radius: Tokens.radiusFull
                        color: clearMouse.containsMouse
                            ? Theme.c.colLayer1Hover : Theme.c.colLayer1

                        Text {
                            id: clearText
                            anchors.centerIn: parent
                            text: "/clear"
                            color: Theme.c.colOnLayer1
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                messageInputField.text = ""
                                root.handleInput("/clear")
                            }
                        }
                    }
                }
            }
        }
    }
}
