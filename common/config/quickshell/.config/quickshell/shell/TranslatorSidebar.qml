import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Translator sidebar tab — dots-hyprland `sidebarLeft/Translator.qml`
// (SETTINGS-2, D-205, D-214). Mirrors the dots layout: target-language button
// on top, a TextCanvas output card (copy + web search actions), source
// language button, and a TextCanvas input card (paste + clear actions,
// character counter). Languages come from `trans -list-languages` and a
// SelectionDialog radio list; translation is debounced 300 ms.
Item {
    id: root

    // dots Translator.padding
    property real padding: 4

    // Widgets
    property var inputField: inputCanvas.inputTextArea

    // Widget variables
    property string translatedText: ""
    property var languages: []

    // Options (dots Config.options.language.translator defaults: both auto)
    property string targetLanguage: ShellSettings.translatorTargetLanguage
        || "auto"
    property string sourceLanguage: ShellSettings.translatorSourceLanguage
        || "auto"
    property string hostLanguage: targetLanguage

    // States
    property bool showLanguageSelector: false
    property bool languageSelectorTarget: false

    function showLanguageSelectorDialog(isTargetLang) {
        root.languageSelectorTarget = isTargetLang
        root.showLanguageSelector = true
    }

    function focusActiveItem() {
        root.forceActiveFocus()
    }

    onFocusChanged: (focus) => {
        if (focus && root.inputField) {
            root.inputField.forceActiveFocus()
        }
    }

    Timer {
        id: translateTimer
        // dots sidebar.translator.delay
        interval: 300
        repeat: false
        onTriggered: () => {
            if (root.inputField
                    && root.inputField.text.trim().length > 0) {
                translateProc.running = false
                translateProc.buffer = ""
                translateProc.command = ["trans", "-brief", "-no-bidi",
                    "-source", root.sourceLanguage,
                    "-target", root.targetLanguage,
                    root.inputField.text.trim()]
                translateProc.running = true
            } else {
                root.translatedText = ""
            }
        }
    }

    Process {
        id: translateProc
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => {
                translateProc.buffer += data + "\n"
            }
        }
        onExited: (exitCode, exitStatus) => {
            // With -brief mode, we get output with no metadata
            root.translatedText = translateProc.buffer.trim()
        }
    }

    Process {
        id: getLanguagesProc
        command: ["trans", "-list-languages", "-no-bidi"]
        property var bufferList: ["auto"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                getLanguagesProc.bufferList.push(data.trim())
            }
        }
        onExited: (exitCode, exitStatus) => {
            // Ensure "auto" is always the first language
            let langs = getLanguagesProc.bufferList
                .filter(lang => lang.trim().length > 0 && lang !== "auto")
                .sort((a, b) => a.localeCompare(b))
            langs.unshift("auto")
            root.languages = langs
            getLanguagesProc.bufferList = []
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.padding
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: contentColumn.implicitHeight
            boundsBehavior: Flickable.DragOverBounds
            maximumFlickVelocity: 3500

            ColumnLayout {
                id: contentColumn
                anchors.fill: parent

                TranslatorLanguageSelectorButton { // Target language button
                    id: targetLanguageButton
                    displayText: root.targetLanguage
                    onClicked: {
                        root.showLanguageSelectorDialog(true)
                    }
                }

                TranslatorTextCanvas { // Content translation
                    id: outputCanvas
                    isInput: false
                    placeholderText: "Translation goes here..."
                    property bool hasTranslation: (root.translatedText.trim().length > 0)
                    text: hasTranslation ? root.translatedText : ""

                    TranslatorGroupButton {
                        enabled: outputCanvas.displayedText.trim().length > 0
                        iconName: "content_copy"
                        iconColor: enabled
                            ? Theme.c.colOnLayer1 : Theme.c.colSubtext
                        onClicked: {
                            Quickshell.clipboardText = outputCanvas.displayedText
                        }
                    }
                    TranslatorGroupButton {
                        enabled: outputCanvas.displayedText.trim().length > 0
                        iconName: "travel_explore"
                        iconColor: enabled
                            ? Theme.c.colOnLayer1 : Theme.c.colSubtext
                        onClicked: {
                            let url = ShellSettings.searchEngineBaseUrl
                                + outputCanvas.displayedText
                            for (let site of (ShellSettings.searchExcludedSites || [])) {
                                url += ` -site:${site}`
                            }
                            Qt.openUrlExternally(url)
                        }
                    }
                }
            }
        }

        TranslatorLanguageSelectorButton { // Source language button
            id: sourceLanguageButton
            displayText: root.sourceLanguage
            onClicked: {
                root.showLanguageSelectorDialog(false)
            }
        }

        TranslatorTextCanvas { // Content input
            id: inputCanvas
            isInput: true
            placeholderText: "Enter text to translate..."
            onInputTextChanged: {
                translateTimer.restart()
            }

            TranslatorGroupButton {
                iconName: "content_paste"
                iconColor: enabled
                    ? Theme.c.colOnLayer1 : Theme.c.colSubtext
                onClicked: {
                    root.inputField.text = String(Quickshell.clipboardText || "")
                }
            }
            TranslatorGroupButton {
                enabled: inputCanvas.inputTextArea
                    && inputCanvas.inputTextArea.text.length > 0
                iconName: "close"
                iconColor: enabled
                    ? Theme.c.colOnLayer1 : Theme.c.colSubtext
                onClicked: {
                    root.inputField.text = ""
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.showLanguageSelector
        visible: root.showLanguageSelector
        z: 9999
        sourceComponent: TranslatorSelectionDialog {
            id: languageSelectorDialog
            titleText: "Select Language"
            items: root.languages
            defaultChoice: root.languageSelectorTarget
                ? root.targetLanguage : root.sourceLanguage
            onCanceled: () => {
                root.showLanguageSelector = false
            }
            onSelected: (result) => {
                root.showLanguageSelector = false
                if (!result || result.length === 0)
                    return // No selection made

                if (root.languageSelectorTarget) {
                    root.targetLanguage = result
                    ShellSettings.setTranslatorTargetLanguage(result)
                } else {
                    root.sourceLanguage = result
                    ShellSettings.setTranslatorSourceLanguage(result)
                }

                translateTimer.restart() // Restart translation after language change
            }
        }
    }
}
