import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "Tokens.js" as Tokens

// Site favicon loader — dots-hyprland Favicon (D-219). Downloads a 32 px
// Google favicon into the shell cache (once) and renders it circle-cropped.
IconImage {
    id: root

    property string url: ""
    property string displayText: ""
    property real size: 32
    property string downloadUserAgent: ""
    property string faviconDownloadPath: String(Quickshell.env("HOME") || "")
        + "/.cache/quickshell/favicons"
    readonly property string domainName: url.indexOf("vertexaisearch") >= 0
        ? String(displayText || "") : String(url || "").split("/")[2]
    readonly property string faviconUrl:
        "https://www.google.com/s2/favicons?domain=" + domainName + "&sz=32"
    readonly property string fileName: domainName + ".ico"
    readonly property string faviconFilePath: faviconDownloadPath + "/" + fileName
    property string urlToLoad: ""

    implicitSize: size
    source: urlToLoad !== "" ? Qt.resolvedUrl(urlToLoad) : ""

    onUrlChanged: startDownload()
    Component.onCompleted: startDownload()

    function startDownload() {
        if (root.domainName === "")
            return
        downloadProcess.running = false
        downloadProcess.running = true
    }

    Process {
        id: downloadProcess
        running: false
        command: ["bash", "-c",
            "mkdir -p '" + root.faviconDownloadPath + "' && { [ -f '"
            + root.faviconFilePath + "' ] || curl -s '" + root.faviconUrl
            + "' -o '" + root.faviconFilePath + "' -L -H 'User-Agent: "
            + root.downloadUserAgent + "'; }"]
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0)
                root.urlToLoad = root.faviconFilePath
        }
    }

    layer.enabled: true
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: root.implicitSize
            height: root.implicitSize
            radius: Tokens.radiusFull
        }
    }
}
