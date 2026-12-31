import QtQuick
import Quickshell
import Quickshell.Io
import "Tokens.js" as Tokens

// Freedesktop thumbnail image — dots-hyprland ThumbnailImage (D-219).
// Looks up/creates a cached thumbnail at
// ~/.cache/quickshell/thumbnails/<size>/<md5>.png using ImageMagick when a
// thumbnail is missing.
StyledImage {
    id: root

    property bool generateThumbnail: true
    required property string sourcePath
    property string thumbnailSizeName: "normal"
    readonly property var thumbnailSizes: ({
        "normal": 128,
        "large": 256,
        "x-large": 512,
        "xx-large": 1024
    })
    readonly property string cacheDir: String(Quickshell.env("HOME") || "")
        + "/.cache/quickshell/thumbnails/" + thumbnailSizeName
    readonly property string thumbnailPath: {
        if (!sourcePath || sourcePath.length === 0)
            return ""
        var hash = Qt.md5("file://" + String(sourcePath))
        return cacheDir + "/" + hash + ".png"
    }

    source: thumbnailPath !== "" ? Qt.resolvedUrl("file://" + thumbnailPath)
        : ""
    asynchronous: true
    smooth: true
    mipmap: false

    onThumbnailPathChanged: generate()
    Component.onCompleted: if (generateThumbnail) generate()

    function generate() {
        if (!generateThumbnail || thumbnailPath === "")
            return
        var maxSize = thumbnailSizes[thumbnailSizeName] || 256
        thumbProcess.running = false
        thumbProcess.command = ["bash", "-c",
            "mkdir -p '" + cacheDir + "' && { [ -f '" + thumbnailPath
            + "' ] && exit 0 || magick '" + sourcePath + "' -resize "
            + maxSize + "x" + maxSize + " '" + thumbnailPath + "'; }"]
        thumbProcess.running = true
    }

    Process {
        id: thumbProcess
        running: false
        onExited: (exitCode, exitStatus) => {
            var s = root.thumbnailPath
            root.source = ""
            root.source = Qt.resolvedUrl("file://" + s)
        }
    }
}
