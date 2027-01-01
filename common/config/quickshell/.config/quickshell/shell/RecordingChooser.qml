import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Screen recording chooser overlay (REC-1/2, Phase 7, D-133). Super+Shift+R
// (`qs -c shell ipc call shell toggle record`) opens it when idle and stops an
// active recording otherwise; the recording indicator (RecordingIndicator.qml)
// follows ~/.config/quickshell-state/recording.json live. Choosing a region
// (slurp) or the full screen starts `record.sh start`; audio capture of the
// system sound is optional per recording (REC-1).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "record"
    property bool audio: false
    property string errorText: ""

    function start(mode) {
        if (startProc.running)
            return
        errorText = ""
        startProc.command = ["bash", home + "/.config/hypr/scripts/record.sh",
            "start", mode, audio ? "audio" : "no"]
        startProc.running = true
        ShellState.closeOverlay()
    }

    readonly property string home: String(Quickshell.env("HOME") || "")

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
    WlrLayershell.namespace: "quickshell-recording-chooser"

    Process {
        id: startProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen)
            errorText = ""
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeOverlay()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(Tokens.popupWidth + Tokens.gapHuge * 2, parent.width - Tokens.gapHuge * 2)
        height: chooserCol.implicitHeight + Tokens.gapLarge * 2
        radius: Tokens.radiusLarge
        color: Theme.c.colLayer0NoBlur
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: chooserCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: "radio_button_checked"
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colError
                }
                Text {
                    Layout.fillWidth: true
                    text: "Screen recording"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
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

            Text {
                Layout.fillWidth: true
                text: "Record a selected region or the full screen to ~/Videos/Recordings — "
                    + "stop with Super+Shift+R or the indicator's Stop button. A notification reports the saved file."
                wrapMode: Text.Wrap
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapSmall

                Text {
                    Layout.fillWidth: true
                    text: "Capture system audio"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
                Switch {
                    checked: root.audio
                    onToggled: (value) => root.audio = value
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                ShellButton {
                    Layout.fillWidth: true
                    icon: "crop_free"
                    text: "Record region"
                    primary: true
                    onClicked: root.start("region")
                }
                ShellButton {
                    Layout.fillWidth: true
                    icon: "desktop_windows"
                    text: "Full screen"
                    primary: true
                    onClicked: root.start("full")
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.errorText !== ""
                text: root.errorText
                wrapMode: Text.Wrap
                color: Theme.c.colError
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }
}
