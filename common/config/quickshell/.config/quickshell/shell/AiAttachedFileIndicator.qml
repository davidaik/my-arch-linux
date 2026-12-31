import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

// Shows the file attached to the next (or a past) AI message, with a mime
// icon, image preview and remove button (dots-hyprland
// aiChat/AttachedFileIndicator.qml, D-215).
Rectangle {
    id: root

    signal remove()
    property string filePath: ""
    property bool canRemove: true
    property string mimeType: ""
    property real imageWidth: -1
    property real imageHeight: -1
    property real maxHeight: 200

    readonly property real previewScale: {
        if (root.imageWidth <= 0 || root.imageHeight <= 0 || width <= 0)
            return 1
        return Math.min(root.maxHeight / root.imageHeight,
            (width - Tokens.gapLarge * 2) / root.imageWidth)
    }

    visible: filePath !== ""
    radius: Tokens.radiusSmall
    color: Theme.c.colLayer2
    implicitHeight: visible ? content.implicitHeight + Tokens.gapMedium * 2 : 0

    onFilePathChanged: refresh()

    Component.onCompleted: {
        if (root.filePath !== "")
            root.refresh()
    }

    function refresh() {
        root.mimeType = ""
        root.imageWidth = -1
        root.imageHeight = -1
        if (root.filePath === "")
            return
        fileTypeProc.command = ["file", "-b", "--mime-type", root.filePath]
        fileTypeProc.running = true
    }

    function iconForMime(mime) {
        if (mime.startsWith("image/"))
            return "image"
        if (mime.startsWith("audio/"))
            return "music_note"
        if (mime.startsWith("video/"))
            return "movie"
        if (mime === "application/pdf")
            return "picture_as_pdf"
        if (mime.startsWith("text/"))
            return "description"
        return "file_present"
    }

    Process {
        id: fileTypeProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.mimeType = String(this.text || "").trim()
                if (root.mimeType.startsWith("image/")) {
                    imageSizeProc.command = ["identify", "-format", "%wx%h", root.filePath]
                    imageSizeProc.running = true
                }
            }
        }
    }

    Process {
        id: imageSizeProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const dimensions = String(this.text || "").split("x")
                root.imageWidth = parseInt(dimensions[0])
                root.imageHeight = parseInt(dimensions[1])
            }
        }
    }

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: Tokens.gapMedium
            rightMargin: Tokens.gapMedium
            topMargin: Tokens.gapMedium
        }
        spacing: Tokens.gapSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Icon {
                Layout.alignment: Qt.AlignTop
                name: root.iconForMime(root.mimeType)
                size: Tokens.fontSizeHuge
                color: Theme.c.colOnLayer1
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 4
                text: root.filePath
                elide: Text.ElideMiddle
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMono
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                textFormat: Text.PlainText
            }
            AiMessageControlButton {
                Layout.alignment: Qt.AlignTop
                visible: root.canRemove
                icon: "close"
                tooltip: "Detach file"
                onClicked: root.remove()
            }
        }

        Loader {
            id: imagePreviewLoader
            visible: root.imageWidth > 0 && root.imageHeight > 0
            Layout.alignment: Qt.AlignHCenter
            sourceComponent: Item {
                implicitWidth: root.imageWidth * root.previewScale
                implicitHeight: root.imageHeight * root.previewScale

                Image {
                    id: imagePreview
                    anchors.fill: parent
                    source: Qt.resolvedUrl(root.filePath)
                    sourceSize.width: root.imageWidth * root.previewScale
                    sourceSize.height: root.imageHeight * root.previewScale
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: imagePreview.width
                            height: imagePreview.height
                            radius: Tokens.radiusNormal
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.c.colOutlineVariant
                    radius: Tokens.radiusNormal
                }
            }
        }
    }
}
