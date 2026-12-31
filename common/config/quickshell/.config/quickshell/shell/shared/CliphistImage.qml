import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "Tokens.js" as Tokens

// Clipboard image preview — dots-hyprland CliphistImage (D-219). Parses a
// cliphist image entry (`<id>\t<w>x<h>\t...`), decodes it once into the shell
// cache with `cliphist decode`, scales to fit and optionally blurs it.
Rectangle {
    id: root

    property string entry: ""
    property real maxWidth: 200
    property real maxHeight: 200
    property bool blur: false
    property string blurText: "Image hidden"
    property string imageDecodePath: String(Quickshell.env("HOME") || "")
        + "/.cache/quickshell/cliphist"
    property string source: ""

    readonly property int entryNumber: {
        if (!entry)
            return 0
        var match = String(entry).match(/^(\d+)\t/)
        return match ? parseInt(match[1], 10) : 0
    }
    readonly property int imageWidth: {
        var match = String(entry || "").match(/(\d+)x(\d+)/)
        return match ? parseInt(match[1], 10) : 0
    }
    readonly property int imageHeight: {
        var match = String(entry || "").match(/(\d+)x(\d+)/)
        return match ? parseInt(match[2], 10) : 0
    }
    readonly property string imageDecodeFileName: String(entryNumber)
    readonly property string imageDecodeFilePath: imageDecodePath + "/"
        + imageDecodeFileName
    readonly property real imageScale: (imageWidth > 0 && imageHeight > 0)
        ? Math.min(maxWidth / imageWidth, maxHeight / imageHeight, 1) : 1

    color: Theme.c.colLayer1
    radius: Tokens.radiusSmall
    implicitHeight: imageHeight * imageScale
    implicitWidth: imageWidth * imageScale
    clip: true

    Component.onCompleted: decodeProcess.running = true

    Process {
        id: decodeProcess
        command: ["bash", "-c",
            "mkdir -p '" + root.imageDecodePath + "' && { [ -f '"
            + root.imageDecodeFilePath + "' ] || printf '%s' '"
            + String(root.entry).replace(/'/g, "'\\''")
            + "' | cliphist decode > '" + root.imageDecodeFilePath + "'; }"]
        onExited: (exitCode, exitStatus) => {
            root.source = exitCode === 0 ? root.imageDecodeFilePath : ""
        }
    }

    Component.onDestruction: {
        if (root.imageDecodeFilePath !== "")
            Quickshell.execDetached(["bash", "-c",
                "[ -f '" + root.imageDecodeFilePath + "' ] && rm -f '"
                + root.imageDecodeFilePath + "'"])
    }

    StyledImage {
        id: image
        anchors.fill: parent
        source: root.source !== "" ? Qt.resolvedUrl(root.source) : ""
        fillMode: Image.PreserveAspectFit
        antialiasing: true
    }

    Loader {
        active: root.blur
        anchors.fill: parent
        sourceComponent: Rectangle {
            color: Tokens.withAlpha(Theme.c.colLayer0, 0.5)

            Column {
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                MaterialSymbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "visibility_off"
                    iconSize: 28
                    color: Theme.c.colOnSurface
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.blurText
                    color: Theme.c.colOnSurface
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                }
            }
        }
    }
}
