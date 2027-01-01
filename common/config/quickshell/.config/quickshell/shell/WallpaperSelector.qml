import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Wallpaper selector overlay (THEME-1…5, SETTINGS-2, Phase 7, D-131).
// 1200 × 690 card (D-46): thumbnail grid of the images in
// ShellSettings.wallpaperDir (the bundled set is copied to
// ~/.local/share/wallpapers by control-center.sh, D-39), the current wallpaper
// marked; selecting one calls ShellSettings.setWallpaper(), which runs
// theme-apply.sh — hyprpaper sets the wallpaper on every monitor (THEME-5) and
// matugen regenerates the palette live (THEME-2). Esc / click outside / close
// button closes (SHELL-2).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "wallpaper"
    property var wallpapers: []
    property string errorText: ""

    function refresh() {
        if (!listProc.running)
            listProc.running = true
    }

    function fileName(path) {
        var parts = String(path || "").split("/")
        return parts.length > 0 ? parts[parts.length - 1] : String(path || "")
    }

    function isCurrent(path) {
        return ShellSettings.wallpaper !== "" && String(path) === String(ShellSettings.wallpaper)
    }

    Component.onCompleted: refresh()
    onIsOpenChanged: {
        if (!isOpen)
            return
        // System file picker (dots wallpaperSelector.useSystemFileDialog,
        // D-205): open the native Qt file dialog instead of the thumbnail
        // grid and apply the selected image directly.
        if (ShellSettings.wallpaperSelectorUseSystemFileDialog) {
            ShellState.closeOverlay()
            fileDialog.open()
            return
        }
        refresh()
    }

    FileDialog {
        id: fileDialog
        title: "Choose a wallpaper"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)", "All files (*)"]
        currentFolder: "file://" + ShellSettings.wallpaperDir
        onAccepted: {
            var path = String(selectedFile || "")
            if (path.indexOf("file://") === 0)
                path = path.substring(7)
            ShellSettings.setWallpaper(path)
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
    WlrLayershell.namespace: "quickshell-wallpaper"

    Process {
        id: listProc
        command: ["sh", "-c",
            "dir=\"$1\"; case \"$dir\" in \"~\") dir=\"$HOME\";; \"~/\"*) dir=\"$HOME/${dir#\\~/}\";; esac; if [ -d \"$dir\" ]; then find \"$dir\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) | sort; fi",
            "sh", ShellSettings.wallpaperDir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                var out = []
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line !== "")
                        out.push(line)
                }
                root.wallpapers = out
                root.errorText = ""
            }
        }
    }

    Process {
        id: applyProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeOverlay()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(Tokens.wallpaperSelectorWidth, parent.width - Tokens.gapHuge * 2)
        height: Math.min(Tokens.wallpaperSelectorHeight, parent.height - Tokens.gapHuge * 2)
        radius: Tokens.radiusLarge
        color: Theme.c.colLayer0NoBlur
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapHuge
            spacing: Tokens.gapLarge

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: "wallpaper"
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer0
                }
                Text {
                    Layout.fillWidth: true
                    text: "Wallpaper"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Text {
                    text: ShellSettings.wallpaperDir
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    elide: Text.ElideMiddle
                    Layout.maximumWidth: 480
                    textFormat: Text.PlainText
                }
                ShellButton {
                    compact: true
                    icon: "close"
                    onClicked: ShellState.closeOverlay()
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

            Text {
                Layout.fillWidth: true
                visible: root.wallpapers.length === 0
                text: "No wallpapers found in " + ShellSettings.wallpaperDir
                    + " — put images there or change the directory in Settings → Wallpaper."
                wrapMode: Text.Wrap
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.floor((width - Tokens.gapLarge) / 3)
                cellHeight: Tokens.wallpaperThumbHeight + Tokens.gapHuge
                model: root.wallpapers
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: thumbCard
                    required property var modelData
                    required property int index

                    width: grid.cellWidth - Tokens.gapLarge / 2
                    height: grid.cellHeight - Tokens.gapMedium
                    radius: Tokens.radiusNormal
                    color: Theme.c.colLayer1
                    border.width: root.isCurrent(thumbCard.modelData) ? 3 : Tokens.borderWidth
                    border.color: root.isCurrent(thumbCard.modelData)
                        ? Theme.c.colPrimary : Theme.c.colLayer1Border

                    readonly property bool hovered: thumbMouse.containsMouse
                    scale: hovered ? 1.02 : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: Theme.motion(Tokens.durationFastSpatial); easing.type: Easing.OutCubic }
                    }

                    Image {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Tokens.gapSmall
                        height: Tokens.wallpaperThumbHeight - Tokens.gapSmall
                        source: "file://" + String(thumbCard.modelData)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        clip: true
                        sourceSize.width: 360
                        sourceSize.height: 220
                    }

                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: Tokens.gapMedium
                        spacing: Tokens.gapSmall

                        Text {
                            Layout.fillWidth: true
                            text: root.fileName(thumbCard.modelData)
                            elide: Text.ElideMiddle
                            color: Theme.c.colOnLayer1
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                        Icon {
                            visible: root.isCurrent(thumbCard.modelData)
                            name: "check_circle"
                            size: Tokens.iconSize
                            color: Theme.c.colPrimary
                        }
                    }

                    MouseArea {
                        id: thumbMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.errorText = ""
                            ShellSettings.setWallpaper(String(thumbCard.modelData))
                            ShellState.closeOverlay()
                        }
                    }
                }
            }
        }
    }
}
