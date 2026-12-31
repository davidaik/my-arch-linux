import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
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

    readonly property bool suggestionsVisible: root.suggestionList.length > 0
        && messageInputField.text.length > 0
    readonly property string selectedSuggestionDescription:
        (root.suggestionList[root.suggestionIndex]?.description) ?? ""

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
            description: "Set temperature (randomness) of non-reasoning models. Values range between 0 and 2. Default is 0.5. Built-in online models use the provider default.",
            execute: (args) => {
                if (args.length === 0 || args[0] === "get")
                    Ai.printTemperature()
                else
                    Ai.setTemperature(parseFloat(args[0]))
            }
        },
        {
            name: "test",
            description: "Markdown test",
            execute: () => {
                Ai.addMessage("<think>\nA longer think block to test revealing animation\n</think>\n## Markdown test\n### Formatting\n\n- *Italic*, `Monospace`, **Bold**, [Link](https://example.com)\n\n### Table\n\n| Feature | Quickshell |\n|---|---|\n| Toolkit | Qt |\n| Language | QML |\n\n### Code block\n\n```cpp\n#include <iostream>\nint main() { std::cout << \"Hello\"; }\n```\n", Ai.interfaceRole)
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

    function fuzzyMatches(text, query) {
        if (query.length === 0)
            return true
        const hay = String(text).toLowerCase()
        const needle = String(query).toLowerCase()
        if (hay.indexOf(needle) >= 0)
            return true
        let qi = 0
        for (let i = 0; i < hay.length && qi < needle.length; i++) {
            if (hay.charAt(i) === needle.charAt(qi))
                qi++
        }
        return qi === needle.length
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
            list = Ai.modelList.filter(m => root.fuzzyMatches(m, query))
                .map(m => ({
                    name: root.commandPrefix + "model " + m,
                    displayName: (Ai.models[m]?.name || m),
                    description: (Ai.models[m]?.description || "")
                }))
        } else if (parts.length >= 2 && cmd === "prompt") {
            list = Ai.promptFiles.filter(f => root.fuzzyMatches(f, query))
                .map(f => ({
                    name: root.commandPrefix + "prompt " + f,
                    displayName: root.trimExt(f),
                    description: "Load prompt from " + f
                }))
        } else if (parts.length >= 2 && (cmd === "save" || cmd === "load")) {
            list = Ai.savedChats.filter(f => root.fuzzyMatches(f, query))
                .map(f => {
                    const chatName = root.trimExt(f).trim()
                    return {
                        name: root.commandPrefix + cmd + " " + chatName,
                        displayName: chatName,
                        description: (cmd === "save" ? "Save chat to " : "Load chat from ") + f
                    }
                })
        } else if (parts.length >= 2 && cmd === "tool") {
            list = Ai.availableTools.filter(t => root.fuzzyMatches(t, query))
                .map(t => ({
                    name: root.commandPrefix + "tool " + t,
                    displayName: t,
                    description: (Ai.toolDescriptions[t] || "")
                }))
        } else {
            list = root.allCommands.filter(c => root.fuzzyMatches(c.name, cmd))
                .map(c => ({
                    name: root.commandPrefix + c.name,
                    displayName: root.commandPrefix + c.name,
                    description: c.description
                }))
        }
        root.suggestionList = list.slice(0, 10)
        root.suggestionIndex = Math.min(root.suggestionIndex,
            Math.max(0, root.suggestionList.length - 1))
        if (root.suggestionIndex < 0)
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

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    function insertTextAtCursor(text) {
        if (!text)
            return
        const pos = messageInputField.cursorPosition
        messageInputField.insert(pos, text)
        messageInputField.cursorPosition = pos + String(text).length
        messageInputField.forceActiveFocus()
    }

    function decodeCliphistImage(id) {
        const path = Quickshell.cachePath("ai-cliphist-" + id + ".png")
        const dir = path.substring(0, path.lastIndexOf("/"))
        cliphistDecodeProc.targetPath = path
        cliphistDecodeProc.command = ["bash", "-c",
            "mkdir -p " + root.shellQuote(dir)
            + " && cliphist decode " + id + " > " + root.shellQuote(path)]
        cliphistDecodeProc.running = true
    }

    function handleClipboardEntry(entry) {
        const raw = String(entry || "")
        if (/^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(raw)) {
            const match = raw.match(/^(\d+)\t/)
            if (match) {
                root.decodeCliphistImage(match[1])
                return
            }
        }
        const clean = raw.replace(/^\d+\t/, "")
        if (clean.startsWith("file://")) {
            Ai.attachFile(decodeURIComponent(clean))
            return
        }
        root.insertTextAtCursor(String(Quickshell.clipboardText || ""))
    }

    Process {
        id: cliphistProbe
        property bool pendingPaste: false
        command: ["bash", "-c", "cliphist list 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (!cliphistProbe.pendingPaste)
                    return
                cliphistProbe.pendingPaste = false
                root.handleClipboardEntry(String(this.text || "").replace(/\r?\n$/, ""))
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (cliphistProbe.pendingPaste) {
                cliphistProbe.pendingPaste = false
                root.insertTextAtCursor(String(Quickshell.clipboardText || ""))
            }
        }
    }

    Process {
        id: cliphistDecodeProc
        property string targetPath: ""
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && targetPath !== "")
                Ai.attachFile(targetPath)
            targetPath = ""
        }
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
            if (event.modifiers & Qt.ShiftModifier) {
                // Shift+Ctrl+V = plain paste.
                root.insertTextAtCursor(String(Quickshell.clipboardText || ""))
                event.accepted = true
                return
            }
            // Use cliphist to detect image entries and file:// URIs (dots
            // behaviour); plain text falls back to inserting the clipboard.
            cliphistProbe.pendingPaste = true
            cliphistProbe.running = true
            event.accepted = true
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

        // Messages
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: messageListView
                anchors.fill: parent
                clip: true
                spacing: 10
                boundsBehavior: Flickable.DragOverBounds
                maximumFlickVelocity: 3500
                topMargin: statusBg.implicitHeight + 12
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

            // Scroll edge fades (dots ScrollEdgeFade)
            Item {
                id: scrollEdgeFade
                z: 1
                anchors.fill: parent
                readonly property color fadeColor: Theme.c.colLayer1

                Rectangle {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }
                    height: 40
                    opacity: !messageListView.atYBeginning ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveEffects
                        }
                    }
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: scrollEdgeFade.fadeColor
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.rgba(scrollEdgeFade.fadeColor.r,
                                scrollEdgeFade.fadeColor.g,
                                scrollEdgeFade.fadeColor.b, 0)
                        }
                    }
                }
                Rectangle {
                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                    }
                    height: 40
                    opacity: !messageListView.atYEnd ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveEffects
                        }
                    }
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Qt.rgba(scrollEdgeFade.fadeColor.r,
                                scrollEdgeFade.fadeColor.g,
                                scrollEdgeFade.fadeColor.b, 0)
                        }
                        GradientStop {
                            position: 1.0
                            color: scrollEdgeFade.fadeColor
                        }
                    }
                }
            }

            // Status pill overlay (dots statusBg): API key, temperature, tokens.
            Rectangle {
                id: statusBg
                z: 2
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: 4
                }
                implicitWidth: statusRowLayout.implicitWidth + Tokens.gapMedium * 2 + 4
                implicitHeight: Math.max(statusRowLayout.implicitHeight, 38)
                radius: Tokens.radiusNormal - root.padding
                border.width: Tokens.borderWidth
                border.color: Theme.c.colLayer2Border
                color: messageListView.atYBeginning
                    ? Theme.c.colLayer2 : Theme.c.colLayer2Base
                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }

                RowLayout {
                    id: statusRowLayout
                    anchors.centerIn: parent
                    spacing: Tokens.gapMedium

                    AiStatusItem {
                        icon: Ai.currentModelHasApiKey ? "key" : "key_off"
                        description: Ai.currentModelHasApiKey
                            ? "API key is set\nChange with /key YOUR_API_KEY"
                            : "No API key\nSet it with /key YOUR_API_KEY"
                    }
                    Rectangle {
                        implicitWidth: 4
                        implicitHeight: 4
                        radius: 2
                        color: Theme.c.colOutlineVariant
                    }
                    AiStatusItem {
                        icon: "device_thermostat"
                        statusText: Ai.currentModelSupportsTemperature
                            ? Number(Ai.temperature).toFixed(1) : "auto"
                        description: Ai.currentModelSupportsTemperature
                            ? "Temperature\nChange with /temp VALUE"
                            : "Temperature: provider default\nThis model manages its own sampling"
                    }
                    Rectangle {
                        visible: Ai.tokenCount.total > 0
                        implicitWidth: 4
                        implicitHeight: 4
                        radius: 2
                        color: Theme.c.colOutlineVariant
                    }
                    AiStatusItem {
                        visible: Ai.tokenCount.total > 0
                        icon: "token"
                        statusText: String(Ai.tokenCount.total)
                        description: "Total token count\nInput: " + Ai.tokenCount.input
                            + "\nOutput: " + Ai.tokenCount.output
                    }
                }
            }

            // Page placeholder (dots PagePlaceholder)
            Item {
                id: placeholder
                z: 2
                anchors.fill: parent
                visible: opacity > 0
                opacity: Ai.messageIDs.length === 0 ? 1 : 0
                readonly property real enterOffset: 30 * (1 - opacity)

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEnter)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveEmphasizedDecel
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -placeholder.enterOffset
                    width: Math.min(parent.width * 0.85, 380)
                    spacing: 5

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 80
                        implicitHeight: 80
                        radius: Tokens.radiusLarge
                        color: Theme.c.colSecondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: "neurology"
                            size: 52
                            color: Theme.c.colOnSecondaryContainer
                            rotation: -30 * (1 - placeholder.opacity)
                        }
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Large language models"
                        color: Theme.c.colOutline
                        font.family: Tokens.fontTitle
                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Type /key to get started with online models\nUse /model to pick a model\nCtrl+Shift+O to clear the chat"
                        color: Theme.c.colOutline
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }
            }

            AiScrollToBottomButton {
                z: 3
                target: messageListView
            }
        }

        // Selected slash-command description + keycap hints (dots DescriptionBox)
        AiDescriptionBox {
            visible: root.suggestionsVisible
            text: root.selectedSuggestionDescription
            showArrows: root.suggestionList.length > 1
        }

        // Suggestion chips (dots FlowButtonGroup)
        Flow {
            id: suggestionFlow
            visible: root.suggestionsVisible
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Repeater {
                id: suggestionRepeater
                model: root.suggestionsVisible ? root.suggestionList.slice(0, 10) : []

                delegate: Rectangle {
                    id: suggestionChip
                    required property var modelData
                    required property int index

                    implicitHeight: 30
                    implicitWidth: chipText.implicitWidth + Tokens.gapLarge
                    radius: Tokens.radiusSmall
                    color: index === root.suggestionIndex
                        ? Theme.c.colSecondaryContainerHover
                        : Theme.c.colSecondaryContainer
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }

                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: modelData.displayName ?? modelData.name
                        color: Theme.c.colOnSurface
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        textFormat: Text.PlainText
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

        // Input area
        Rectangle {
            id: inputWrapper
            Layout.fillWidth: true
            radius: Tokens.radiusNormal - root.padding
            color: Theme.c.colLayer2
            implicitHeight: inputColumn.implicitHeight + Tokens.gapSmall * 2
            clip: true

            Behavior on implicitHeight {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationDefaultSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                }
            }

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
                        Layout.preferredHeight: Math.min(root.height * 3 / 5,
                            Math.max(40, messageInputField.implicitHeight))
                        clip: true
                        ScrollBar.vertical.policy: ScrollBar.AsNeeded

                        TextArea {
                            id: messageInputField
                            anchors.fill: parent
                            wrapMode: TextEdit.Wrap
                            padding: 10
                            color: activeFocus
                                ? Theme.c.colOnSurface : Theme.c.colOnSurfaceVariant
                            placeholderText: Translation.tr('Message the model... "%1" for commands').arg(root.commandPrefix)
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

                    Rectangle { // Send button (dots RippleButton, toggled while text is present)
                        id: sendButton
                        Layout.alignment: Qt.AlignBottom
                        Layout.rightMargin: Tokens.gapSmall
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: Tokens.radiusSmall
                        enabled: messageInputField.text.length > 0
                        opacity: enabled ? 1 : 0.4
                        color: !enabled ? "transparent"
                            : sendMouse.pressed ? Theme.c.colPrimaryActive
                            : sendMouse.containsMouse ? Theme.c.colPrimaryHover
                            : Theme.c.colPrimary
                        Behavior on color {
                            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }

                        Ripple {
                            id: sendRipple
                            anchors.fill: parent
                            radius: sendButton.radius
                            color: Theme.c.colPrimaryActive
                            rippleEnabled: sendButton.enabled
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "arrow_upward"
                            size: Tokens.fontSizeHuge
                            color: sendButton.enabled
                                ? Theme.c.colOnPrimary : Theme.c.colOnLayer1Inactive
                        }

                        MouseArea {
                            id: sendMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: sendButton.enabled
                                ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPressed: (event) => sendRipple.fire(event.x, event.y)
                            onReleased: sendRipple.release()
                            onCanceled: sendRipple.release()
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

                    Item { // Model indicator (dots ApiInputBoxIndicator)
                        implicitWidth: modelIndicatorRow.implicitWidth
                        implicitHeight: modelIndicatorRow.implicitHeight

                        RowLayout {
                            id: modelIndicatorRow
                            anchors.centerIn: parent
                            spacing: Tokens.gapTiny * 2

                            Icon {
                                name: "api"
                                size: Tokens.fontSizeNormal
                                color: Theme.c.colOnSurface
                            }
                            Text {
                                text: Ai.getModel().name
                                elide: Text.ElideRight
                                color: Theme.c.colOnSurface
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

                    Item { // Tool indicator (dots ApiInputBoxIndicator)
                        implicitWidth: toolIndicatorRow.implicitWidth
                        implicitHeight: toolIndicatorRow.implicitHeight

                        RowLayout {
                            id: toolIndicatorRow
                            anchors.centerIn: parent
                            spacing: Tokens.gapTiny * 2

                            Icon {
                                name: "service_toolbox"
                                size: Tokens.fontSizeNormal
                                color: Theme.c.colOnSurface
                            }
                            Text {
                                text: Ai.currentTool.charAt(0).toUpperCase() + Ai.currentTool.slice(1)
                                color: Theme.c.colOnSurface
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

                    Rectangle { // "/" command shortcut (dots ApiCommandButton)
                        implicitHeight: 30
                        implicitWidth: slashText.implicitWidth + Tokens.gapLarge
                        radius: Tokens.radiusSmall
                        color: slashMouse.pressed
                            ? Theme.c.colLayer2Active
                            : slashMouse.containsMouse
                                ? Theme.c.colLayer2Hover : Theme.c.colLayer2
                        Behavior on color {
                            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }

                        Text {
                            id: slashText
                            anchors.centerIn: parent
                            text: "/"
                            color: Theme.c.colOnSurface
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: slashMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                messageInputField.text = "/"
                                messageInputField.cursorPosition = 1
                                messageInputField.forceActiveFocus()
                                root.updateSuggestions()
                            }
                        }
                    }

                    Rectangle { // /clear command (dots ApiCommandButton)
                        implicitHeight: 30
                        implicitWidth: clearText.implicitWidth + Tokens.gapLarge
                        radius: Tokens.radiusSmall
                        color: clearMouse.pressed
                            ? Theme.c.colLayer2Active
                            : clearMouse.containsMouse
                                ? Theme.c.colLayer2Hover : Theme.c.colLayer2
                        Behavior on color {
                            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }

                        Text {
                            id: clearText
                            anchors.centerIn: parent
                            text: "/clear"
                            color: Theme.c.colOnSurface
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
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
