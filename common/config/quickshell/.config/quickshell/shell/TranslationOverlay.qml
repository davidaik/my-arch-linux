import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Translation result overlay (OCR-2, Phase 7, D-132). Shown by
// `qs -c shell ipc call shell open translation` after ocr.sh translates a
// selected screen region; reads ~/.config/quickshell-state/translation.json
// through ShellState (FileView watcher). Shows the translated text, the target
// language and a Copy button (wl-copy); Esc / outside / close closes.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "translation"
    property string copiedLabel: "Copy"

    function copyText() {
        if (ShellState.translationText === "" || copyProc.running)
            return
        copyProc.command = ["wl-copy"]
        copyProc.stdinEnabled = true
        copyProc.running = true
        copiedLabel = "Copied"
        copiedTimer.restart()
    }

    Timer {
        id: copiedTimer
        interval: 1500
        repeat: false
        onTriggered: root.copiedLabel = "Copy"
    }

    // wl-copy reads stdin to EOF; write on started and close stdin right after
    // (the cliphist fix of D-123 applied to the copy path).
    Process {
        id: copyProc
        stdinEnabled: true
        onStarted: {
            copyProc.write(ShellState.translationText)
            copyProc.stdinEnabled = false
        }
    }

    screen: ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-translation"

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeOverlay()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(Tokens.translationWidth, parent.width - Tokens.gapHuge * 2)
        height: Math.min(Tokens.translationHeight, parent.height - Tokens.gapHuge * 2)
        radius: Tokens.radiusLarge
        color: Theme.c.colLayer0NoBlur
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: "translate"
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer0
                }
                Text {
                    Layout.fillWidth: true
                    text: ShellState.translationTarget !== ""
                        ? "Translation → " + ShellState.translationTarget : "Translation"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                ShellButton {
                    compact: true
                    icon: "content_copy"
                    text: root.copiedLabel
                    enabled: ShellState.translationText !== ""
                    onClicked: root.copyText()
                }
                ShellButton {
                    compact: true
                    icon: "close"
                    onClicked: ShellState.closeOverlay()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.c.colOutlineVariant
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: resultText.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    id: resultText
                    width: parent.width
                    text: ShellState.translationText !== ""
                        ? ShellState.translationText
                        : "No translation yet — select a screen region with Super+Shift+T."
                    color: ShellState.translationText !== ""
                        ? Theme.c.colOnLayer0 : Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
            }

            Text {
                Layout.fillWidth: true
                visible: ShellState.translationSource !== ""
                text: "Source: " + ShellState.translationSource
                maximumLineCount: 2
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }
}
