import QtQuick
import Quickshell
import Quickshell.Io
import "Tokens.js" as Tokens

// File/directory icon — dots-hyprland DirectoryIcon (D-219). Directories get
// a folder icon (special names for the XDG folders); files resolve to an
// image thumbnail when `file --mime` reports an image, else a mime icon.
StyledImage {
    id: root

    required property var fileModelData

    property string resolvedIcon: ""
    property bool isImage: false

    asynchronous: true
    fillMode: Image.PreserveAspectFit
    source: root.isImage
        ? (root.fileModelData ? String(root.fileModelData.fileUrl || "")
            : "")
        : (root.resolvedIcon !== "" ? root.resolvedIcon : "")

    function updateSource() {
        var m = root.fileModelData
        if (!m)
            return
        if (m.fileIsDir) {
            var name = String(m.fileName || "").toLowerCase()
            var special = ["documents", "downloads", "music", "pictures",
                "videos"]
            root.resolvedIcon = Quickshell.iconPath(
                special.indexOf(name) >= 0 ? "folder-" + name : "inode-directory")
            root.isImage = false
        } else {
            root.resolvedIcon = Quickshell.iconPath("application-x-zerosize")
            root.isImage = false
        }
    }

    Component.onCompleted: updateSource()
    onFileModelDataChanged: {
        updateSource()
        mimeProcess.running = false
        mimeProcess.running = true
    }
    onStatusChanged: {
        if (status === Image.Error)
            source = Quickshell.iconPath("error")
    }

    Process {
        id: mimeProcess
        running: root.fileModelData ? !root.fileModelData.fileIsDir : false
        command: ["file", "--mime", "-b",
            root.fileModelData ? String(root.fileModelData.filePath || "")
                : ""]
        stdout: StdioCollector {
            onStreamFinished: {
                var mime = String(text || "").split(";")[0].replace("/", "-")
                var isImageMime = /^image-(png|jpeg|gif|webp|bmp|svg\+xml|tiff|x-icon)$/
                    .test(mime)
                if (isImageMime) {
                    root.isImage = true
                    root.source = root.fileModelData
                        ? String(root.fileModelData.fileUrl || "") : ""
                } else {
                    root.isImage = false
                    root.resolvedIcon = Quickshell.iconPath(mime,
                        "image-missing")
                }
            }
        }
    }
}
