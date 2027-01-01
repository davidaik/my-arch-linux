import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "shared"
import "shared/MaterialShapes.js" as MaterialShapes
import "shared/Tokens.js" as Tokens

// Artwork of one item in the Files grid, list and details pane (FILES-52,
// FILES-54, D-279, D-300, D-304). Three looks, all from palette roles:
//   folder      a two-tone folder, with an emblem on the XDG folders
//   thumbnail   the picture in a rounded tile (images by Qt; video, PDF and
//               audio covers by files-thumb.sh, cached under
//               ~/.cache/files/thumbnails/ and cached negatively on failure)
//   other file  a Material shape per file type holding the type symbol, so
//               types differ by silhouette and not only by a small glyph
// The "System icons" setting (filesIconStyle, D-301) draws folders and files
// from the desktop icon theme instead; thumbnails stay in both styles.
Item {
    id: root

    property string sourcePath: ""
    property string mime: ""
    property string kind: "file"
    // true fills the tile (grid, list); false shows the whole picture (details).
    // Symbol for kind "view" (Trash, Recent, … in the details pane).
    property string viewSymbol: ""
    property bool crop: true
    // On a selected (secondaryContainer) tile: switch to the primary pair so
    // the artwork keeps its silhouette.
    property bool highlighted: false
    property bool thumbnailsEnabled: ShellSettings.filesThumbnails

    readonly property real artSize: Math.min(width, height)
    readonly property bool isFolder: kind === "dir" || kind === "place"
    readonly property bool isImage: /^image\/(png|jpeg|webp|gif|svg\+xml|bmp|tiff)/.test(mime)
        || /\.(png|jpe?g|webp|gif|svg|bmp|tiff?)$/i.test(sourcePath)
    readonly property bool isVideo: mime.indexOf("video/") === 0
        || /\.(mp4|mkv|webm|mov|avi|m4v|flv)$/i.test(sourcePath)
    readonly property bool isMedia: isVideo || mime.indexOf("audio/") === 0
        || mime === "application/pdf"
        || /\.(mp3|flac|ogg|opus|m4a|aac|wav|pdf)$/i.test(sourcePath)
    readonly property bool wantsThumb: thumbnailsEnabled && sourcePath !== ""
        && kind === "file" && (isImage || isMedia)
    readonly property bool hasThumb: thumb.status === Image.Ready
    property string thumbFile: ""

    // { symbol, shape, tone } for anything without a picture.
    readonly property var look: {
        var n = sourcePath.toLowerCase()
        if (kind === "view")
            return { symbol: viewSymbol, shape: "Cookie9Sided", tone: "primary" }
        if (kind === "volume")
            return { symbol: "hard_drive", shape: "Cookie4Sided", tone: "primary",
                names: ["drive-harddisk"] }
        if (kind === "mtp")
            return { symbol: "smartphone", shape: "Cookie4Sided", tone: "primary",
                names: ["phone"] }
        if (isImage || /^image\//.test(mime))
            return { symbol: "image", shape: "Puffy", tone: "tertiary",
                names: ["image-x-generic"] }
        if (isVideo)
            return { symbol: "movie", shape: "Puffy", tone: "tertiary",
                names: ["video-x-generic"] }
        if (/^audio\//.test(mime) || /\.(mp3|flac|ogg|opus|m4a|aac|wav)$/.test(n))
            return { symbol: "music_note", shape: "Cookie9Sided", tone: "tertiary",
                names: ["audio-x-generic"] }
        if (mime === "application/pdf" || /\.pdf$/.test(n))
            return { symbol: "picture_as_pdf", shape: "Puffy", tone: "error",
                names: ["x-office-document"] }
        if (/zip|compressed|tar|x-7z|x-rar|gzip|x-xz|zstd/.test(mime)
            || /\.(zip|tar|gz|xz|zst|7z|rar)$/.test(n))
            return { symbol: "folder_zip", shape: "Clover4Leaf", tone: "secondary",
                names: ["package-x-generic"] }
        if (/shellscript|executable/.test(mime) || /\.(sh|bash|zsh|fish|appimage)$/.test(n))
            return { symbol: "terminal", shape: "Cookie6Sided", tone: "primary",
                names: ["text-x-script", "application-x-executable"] }
        if (/json|xml|javascript|x-python|x-c|yaml|toml/.test(mime)
            || /\.(py|js|ts|tsx|jsx|qml|lua|c|cpp|h|hpp|rs|go|java|css|html?|json|ya?ml|toml|code-workspace)$/.test(n))
            return { symbol: "code", shape: "Cookie6Sided", tone: "primary",
                names: ["text-x-script"] }
        if (/font/.test(mime) || /\.(ttf|otf|woff2?)$/.test(n))
            return { symbol: "text_fields", shape: "Cookie4Sided", tone: "secondary",
                names: ["font-x-generic"] }
        if (/spreadsheet|csv/.test(mime) || /\.(csv|xlsx?|ods)$/.test(n))
            return { symbol: "table", shape: "Puffy", tone: "secondary",
                names: ["x-office-spreadsheet"] }
        if (/presentation/.test(mime) || /\.(pptx?|odp)$/.test(n))
            return { symbol: "slideshow", shape: "Puffy", tone: "secondary",
                names: ["x-office-presentation"] }
        if (/^text\/|document|msword/.test(mime) || /\.(md|txt|docx?|odt|log|conf|ini)$/.test(n))
            return { symbol: "description", shape: "Puffy", tone: "secondary",
                names: ["text-x-generic"] }
        return { symbol: "draft", shape: "Puffy", tone: "neutral" }
    }
    readonly property color toneColor: highlighted ? Theme.c.colPrimary
        : look.tone === "primary" ? Theme.c.colPrimaryContainer
        : look.tone === "tertiary" ? Theme.c.colTertiaryContainer
        : look.tone === "error" ? Theme.c.colErrorContainer
        : look.tone === "secondary" ? Theme.c.colSecondaryContainer
        : Theme.c.colSurfaceContainerHighest
    readonly property color inkColor: highlighted ? Theme.c.colOnPrimary
        : look.tone === "primary" ? Theme.c.colOnPrimaryContainer
        : look.tone === "tertiary" ? Theme.c.colOnTertiaryContainer
        : look.tone === "error" ? Theme.c.colOnErrorContainer
        : look.tone === "secondary" ? Theme.c.colOnSecondaryContainer
        : Theme.c.colOnSurfaceVariant

    // Emblem for the well-known folders (matched by name inside $HOME).
    readonly property string emblem: {
        if (!isFolder)
            return ""
        var home = String(Quickshell.env("HOME") || "")
        if (sourcePath === home)
            return "home"
        var cut = sourcePath.lastIndexOf("/")
        if (sourcePath.slice(0, cut) !== home)
            return ""
        switch (sourcePath.slice(cut + 1).toLowerCase()) {
        case "pictures": return "image"
        case "videos": return "movie"
        case "music": return "music_note"
        case "documents": return "description"
        case "downloads": return "download"
        case "desktop": return "desktop_windows"
        case "templates": return "note_stack"
        case "public": return "group"
        default: return ""
        }
    }

    // --- System icon theme (D-301) ---
    // First name the theme has; "" falls back to the drawn artwork. The theme
    // reaches this process as QS_ICON_THEME, set by files-open.sh.
    readonly property string systemIcon: {
        if (!FilesIcons.enabled || !FilesIcons.ready || kind === "view")
            return ""
        var names = []
        if (isFolder) {
            var byEmblem = {
                home: ["user-home"], image: ["folder-pictures"], movie: ["folder-videos"],
                music_note: ["folder-music"], description: ["folder-documents"],
                download: ["folder-download", "folder-downloads"],
                desktop_windows: ["user-desktop"], note_stack: ["folder-templates"],
                group: ["folder-publicshare"]
            }
            names = (byEmblem[emblem] || []).concat(["folder", "inode-directory"])
        } else {
            if (kind === "file" && mime !== "")
                names.push(mime.replace("/", "-"))
            names = names.concat(look.names || [])
            if (kind === "file")
                names = names.concat([mime.split("/")[0] + "-x-generic", "text-x-generic"])
        }
        return FilesIcons.resolve(names)
    }
    readonly property bool drawArt: systemIcon === ""
        && (kind === "view" || !FilesIcons.enabled || FilesIcons.ready)

    function fileUrl(path) {
        return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
    }

    Loader {
        anchors.centerIn: parent
        active: root.systemIcon !== "" && !root.hasThumb
        sourceComponent: Image {
            width: root.artSize
            height: root.artSize
            source: root.systemIcon
            sourceSize.width: Math.ceil(root.artSize)
            sourceSize.height: Math.ceil(root.artSize)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
    }

    // --- Folder ---
    Loader {
        anchors.centerIn: parent
        active: root.isFolder && root.drawArt
        sourceComponent: Item {
            id: folder
            width: root.artSize
            height: root.artSize * 0.8
            readonly property color back: root.highlighted
                ? Theme.c.colOnPrimaryContainer : Theme.c.colPrimary
            readonly property color front: root.highlighted
                ? Theme.c.colPrimary : Theme.c.colPrimaryContainer
            readonly property real corner: root.artSize * 0.13

            Rectangle {
                width: parent.width * 0.5
                height: parent.height * 0.5
                radius: folder.corner * 0.8
                color: folder.back
            }
            Rectangle {
                y: parent.height * 0.13
                width: parent.width
                height: parent.height * 0.6
                radius: folder.corner
                color: folder.back
            }
            Rectangle {
                y: parent.height * 0.25
                width: parent.width
                height: parent.height * 0.75
                radius: folder.corner
                color: folder.front

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.emblem !== ""
                    text: root.emblem
                    fill: 1
                    iconSize: Math.round(root.artSize * 0.34)
                    color: root.highlighted ? Theme.c.colOnPrimary : Theme.c.colPrimary
                }
            }
        }
    }

    // --- Picture ---
    ClippingRectangle {
        id: tile
        readonly property real aspect: thumb.implicitHeight > 0
            ? thumb.implicitWidth / thumb.implicitHeight : 1
        anchors.centerIn: parent
        visible: root.hasThumb
        width: root.crop ? root.artSize : Math.min(root.width, root.height * aspect)
        height: root.crop ? root.artSize : Math.min(root.height, root.width / aspect)
        radius: Math.min(Tokens.radiusNormal, root.artSize * 0.2)
        color: "transparent"

        Image {
            id: thumb
            anchors.fill: parent
            source: !root.wantsThumb ? ""
                : root.isImage ? root.fileUrl(root.sourcePath)
                : root.thumbFile !== "" ? root.fileUrl(root.thumbFile) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: root.crop ? 256 : 640
            smooth: true
            mipmap: true
        }

        Rectangle {
            visible: root.isVideo && root.artSize >= 48
            anchors.centerIn: parent
            width: Math.round(root.artSize * 0.38)
            height: width
            radius: width / 2
            color: Theme.c.colPrimaryContainer
            MaterialSymbol {
                anchors.centerIn: parent
                text: "play_arrow"
                fill: 1
                iconSize: Math.round(parent.width * 0.66)
                color: Theme.c.colOnPrimaryContainer
            }
        }
    }

    // --- Shape ---
    Loader {
        anchors.centerIn: parent
        active: !root.isFolder && !root.hasThumb && root.drawArt
        // One bitmap per shape, colour and size, shared by all items (D-304).
        sourceComponent: Image {
            width: root.artSize
            height: root.artSize
            source: MaterialShapes.svgSource(root.look.shape, root.toneColor)
            sourceSize.width: Math.ceil(root.artSize * Screen.devicePixelRatio)
            sourceSize.height: Math.ceil(root.artSize * Screen.devicePixelRatio)
            asynchronous: true
            // Keep the old colour until the new one is ready on selection.
            retainWhileLoading: true

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.look.symbol
                fill: 1
                iconSize: Math.round(root.artSize * 0.44)
                color: root.inkColor
            }
        }
    }

    Process {
        id: thumbProc
        command: ["bash", String(Quickshell.env("HOME") || "")
            + "/.config/quickshell/shell/scripts/files-thumb.sh", root.sourcePath]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var out = String(this.text || "").trim()
                if (out.indexOf("FAIL:") !== 0 && out !== "")
                    root.thumbFile = out
            }
        }
    }

    function request() {
        if (!root.wantsThumb || root.isImage || root.thumbFile !== "")
            return
        if (!thumbProc.running)
            thumbProc.running = true
    }

    // The details pane reuses one instance for every selection.
    onSourcePathChanged: {
        thumbFile = ""
        thumbProc.running = false
        Qt.callLater(request)
    }
    onWantsThumbChanged: Qt.callLater(request)
    Component.onCompleted: request()
}
