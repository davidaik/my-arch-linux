import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Translator sidebar tab — dots-hyprland sidebarLeft Translator (SETTINGS-2,
// D-205). Uses translate-shell (`trans -brief -no-bidi`) through Process,
// debounced input, source/target language selection from a built-in common
// language list, result display with copy, and error handling. Self-contained
// (no dots services or Config).
Item {
    id: root

    property string sourceLanguage: "auto"
    property string targetLanguage: "en"
    property string translatedText: ""
    property string errorText: ""
    property bool translating: false
    property bool copied: false
    property bool showLanguageSelector: false
    property bool languageSelectorTarget: false

    readonly property var languageOptions: [
        { "code": "auto", "name": "Auto detect" },
        { "code": "en", "name": "English" },
        { "code": "de", "name": "German" },
        { "code": "fr", "name": "French" },
        { "code": "es", "name": "Spanish" },
        { "code": "it", "name": "Italian" },
        { "code": "pt", "name": "Portuguese" },
        { "code": "nl", "name": "Dutch" },
        { "code": "pl", "name": "Polish" },
        { "code": "ru", "name": "Russian" },
        { "code": "uk", "name": "Ukrainian" },
        { "code": "tr", "name": "Turkish" },
        { "code": "ar", "name": "Arabic" },
        { "code": "hi", "name": "Hindi" },
        { "code": "zh", "name": "Chinese" },
        { "code": "ja", "name": "Japanese" },
        { "code": "ko", "name": "Korean" }
    ]

    function languageName(code) {
        for (let i = 0; i < root.languageOptions.length; i++) {
            if (root.languageOptions[i].code === code)
                return root.languageOptions[i].name
        }
        return String(code || "")
    }

    function openLanguageSelector(isTarget) {
        root.languageSelectorTarget = isTarget
        root.showLanguageSelector = true
    }

    function translate() {
        if (translateTimer.running)
            translateTimer.stop()
        const text = String(inputArea.text || "").trim()
        if (text === "") {
            root.translatedText = ""
            root.errorText = ""
            root.translating = false
            return
        }
        root.translating = true
        root.errorText = ""
        translateProc.outText = ""
        translateProc.errText = ""
        if (translateProc.running)
            translateProc.running = false
        translateProc.command = ["trans", "-brief", "-no-bidi",
            "-source", root.sourceLanguage,
            "-target", root.targetLanguage, text]
        translateProc.running = true
    }

    function pasteText() {
        const clip = String(Quickshell.clipboardText || "")
        if (clip === "")
            return
        inputArea.text = clip
        translateTimer.restart()
    }

    function clearInput() {
        translateTimer.stop()
        inputArea.text = ""
        root.translatedText = ""
        root.errorText = ""
        root.translating = false
    }

    function copyResult() {
        if (root.translatedText === "")
            return
        Quickshell.clipboardText = root.translatedText
        root.copied = true
        copiedTimer.restart()
    }

    Timer {
        id: translateTimer
        interval: 450
        repeat: false
        onTriggered: root.translate()
    }

    Timer {
        id: copiedTimer
        interval: 1500
        repeat: false
        onTriggered: root.copied = false
    }

    Process {
        id: translateProc
        property string outText: ""
        property string errText: ""
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: translateProc.outText = String(this.text || "")
        }
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: translateProc.errText = String(this.text || "")
        }
        onExited: (exitCode, exitStatus) => {
            root.translating = false
            const out = String(translateProc.outText || "").trim()
            const err = String(translateProc.errText || "").trim()
            if (exitCode === 0) {
                root.translatedText = out
                root.errorText = ""
            } else {
                root.translatedText = ""
                root.errorText = err !== "" ? err : "Translation failed"
            }
        }
    }

    component LanguageButton: Rectangle {
        id: languageButton
        property string label: ""
        signal clicked()
        implicitHeight: 40
        implicitWidth: labelRow.implicitWidth + Tokens.gapLarge * 2
        radius: Tokens.radiusFull
        color: languageMouse.containsMouse
            ? Theme.c.colLayer2Hover : Theme.c.colLayer2

        RowLayout {
            id: labelRow
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            Text {
                text: languageButton.label
                color: Theme.c.colOnLayer2
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightTitle
                textFormat: Text.PlainText
            }
            Icon {
                name: "expand_more"
                size: Tokens.iconSize
                color: Theme.c.colSubtext
            }
        }

        MouseArea {
            id: languageMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: languageButton.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        // Source → target language row.
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            LanguageButton {
                Layout.fillWidth: true
                label: root.languageName(root.sourceLanguage)
                onClicked: root.openLanguageSelector(false)
            }
            Icon {
                name: "arrow_forward"
                size: Tokens.iconSize
                color: Theme.c.colSubtext
            }
            LanguageButton {
                Layout.fillWidth: true
                label: root.languageName(root.targetLanguage)
                onClicked: root.openLanguageSelector(true)
            }
        }

        // Input text area.
        FilledTextArea {
            id: inputArea
            Layout.fillWidth: true
            Layout.preferredHeight: 120
            fieldHeight: 120
            placeholderText: "Enter text to translate..."
            wrapMode: TextEdit.Wrap
            onTextChanged: {
                if (root.showLanguageSelector)
                    return
                translateTimer.restart()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: "content_paste"
                onClicked: root.pasteText()
            }
            ShellButton {
                compact: true
                icon: "close"
                enabled: inputArea.text.length > 0
                onClicked: root.clearInput()
            }
            Text {
                Layout.fillWidth: true
                visible: root.translating
                text: "Translating..."
                elide: Text.ElideRight
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                visible: !root.translating && root.errorText !== ""
                text: root.errorText
                elide: Text.ElideRight
                color: Theme.c.colError
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        // Translation result.
        FilledTextArea {
            id: outputArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 120
            fieldHeight: 120
            readOnly: true
            placeholderText: "Translation goes here..."
            text: root.translatedText
            wrapMode: TextEdit.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Text {
                Layout.fillWidth: true
                text: root.copied ? "Copied"
                    : (root.translatedText !== ""
                        ? root.languageName(root.targetLanguage) : "")
                elide: Text.ElideRight
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
            ShellButton {
                compact: true
                icon: "content_copy"
                text: "Copy"
                enabled: root.translatedText !== ""
                onClicked: root.copyResult()
            }
        }
    }

    // Language selection dialog (dots SelectionDialog).
    Loader {
        anchors.fill: parent
        active: root.showLanguageSelector
        visible: root.showLanguageSelector
        z: 9999
        sourceComponent: Item {
            id: selectorRoot

            MouseArea {
                anchors.fill: parent
                onClicked: root.showLanguageSelector = false
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 20, 300)
                height: Math.min(parent.height - 40, 420)
                radius: Tokens.radiusNormal
                color: Theme.c.colLayer0
                border.width: Tokens.borderWidth
                border.color: Theme.c.colLayer0Border

                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Tokens.gapMedium
                    spacing: Tokens.gapSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.gapSmall

                        Text {
                            Layout.fillWidth: true
                            text: "Select language"
                            color: Theme.c.colOnLayer0
                            font.family: Tokens.fontTitle
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightTitle
                            textFormat: Text.PlainText
                        }
                        ShellButton {
                            compact: true
                            icon: "close"
                            onClicked: root.showLanguageSelector = false
                        }
                    }

                    ListView {
                        id: languageList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: root.languageOptions
                        spacing: Tokens.gapTiny

                        delegate: Rectangle {
                            id: languageRow
                            required property var modelData
                            required property int index
                            width: languageList.width
                            height: 36
                            radius: Tokens.radiusSmall
                            color: {
                                const current = root.languageSelectorTarget
                                    ? root.targetLanguage : root.sourceLanguage
                                if (languageRow.modelData.code === current)
                                    return Theme.c.colPrimaryContainer
                                if (languageMouse.containsMouse)
                                    return Theme.c.colLayer1Hover
                                return "transparent"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Tokens.gapMedium
                                anchors.rightMargin: Tokens.gapMedium
                                spacing: Tokens.gapSmall

                                Text {
                                    Layout.fillWidth: true
                                    text: languageRow.modelData.name
                                    elide: Text.ElideRight
                                    color: Theme.c.colOnLayer0
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    text: languageRow.modelData.code
                                    color: Theme.c.colSubtext
                                    font.family: Tokens.fontNumbers
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                            }

                            MouseArea {
                                id: languageMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.languageSelectorTarget)
                                        root.targetLanguage = languageRow.modelData.code
                                    else
                                        root.sourceLanguage = languageRow.modelData.code
                                    root.showLanguageSelector = false
                                    translateTimer.restart()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
