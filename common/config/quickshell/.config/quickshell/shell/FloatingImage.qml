import QtQuick
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

// Floating image overlay widget (dots overlay/floatingImage/FloatingImage.qml):
// downloads ShellSettings.overlayFloatingImageSource into
// /tmp/quickshell/media/images/<md5> and renders it scaled by
// ShellSettings.overlayFloatingImageScale. Mouse wheel changes the scale.
OverlayFrame {
    id: root

    identifier: "floatingImage"
    title: "Floating Image"
    materialSymbol: "imagesmode"

    showClickabilityButton: false
    resizable: false
    clickthrough: true

    property int imageWidth: 0
    property int imageHeight: 0
    property string imageSource: ShellSettings.overlayFloatingImageSource
    onImageSourceChanged: root.updateSource()

    function updateSource() {
        if (typeof imageDownloader === "undefined" || !imageDownloader)
            return
        if (typeof animatedImage === "undefined" || !animatedImage)
            return
        var url = String(root.imageSource || "")
        if (imageDownloader.running)
            imageDownloader.running = false
        root.imageWidth = 0
        root.imageHeight = 0
        animatedImage.source = ""
        imageDownloader.sourceUrl = url
        imageDownloader.filePath = url === "" ? ""
            : Qt.resolvedUrl("/tmp/quickshell/media/images/" + Qt.md5(url))
        if (url !== "")
            imageDownloader.running = true
    }

    // Override to always persist 0 size (the frame follows the image/scale).
    function savePosition() {
        if (!root.controller)
            return
        root.controller.setGeometry(
            root.identifier,
            Math.round(root.x),
            Math.round(root.y),
            0,
            0
        )
    }

    Component.onCompleted: root.updateSource()

    contentItem: Rectangle {
        id: bg

        anchors.fill: parent
        color: root.pinned ? "transparent" : Theme.c.colSurfaceContainer
        radius: root.contentRadius
        implicitWidth: root.imageWidth * ShellSettings.overlayFloatingImageScale
        implicitHeight: root.imageHeight * ShellSettings.overlayFloatingImageScale

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: bg.width
                height: bg.height
                radius: bg.radius
            }
        }

        WheelHandler {
            onWheel: (event) => {
                if (event.angleDelta.y < 0) {
                    ShellSettings.setOverlayFloatingImageScale(
                        Math.max(0.1, ShellSettings.overlayFloatingImageScale - 0.1))
                } else if (event.angleDelta.y > 0) {
                    ShellSettings.setOverlayFloatingImageScale(
                        Math.min(5.0, ShellSettings.overlayFloatingImageScale + 0.1))
                }
            }
        }

        AnimatedImage {
            id: animatedImage

            anchors.centerIn: parent
            width: root.imageWidth * ShellSettings.overlayFloatingImageScale
            height: root.imageHeight * ShellSettings.overlayFloatingImageScale
            sourceSize: Qt.size(Math.round(width), Math.round(height))
            playing: root.visible
            asynchronous: true
            smooth: true
            source: ""
        }

        ImageDownloaderProcess {
            id: imageDownloader

            filePath: ""
            sourceUrl: ""

            onDone: (path, width, height) => {
                root.imageWidth = width
                root.imageHeight = height
                animatedImage.source = path
            }
        }
    }
}
