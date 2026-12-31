import QtQuick
import Quickshell
import Quickshell.Io

// Image download + dimension probe — port of dots-hyprland
// utils/ImageDownloaderProcess.qml. Downloads sourceUrl to filePath (via bash
// + curl, only when the cached file is missing) and reports the image
// dimensions parsed from `file`'s output through the `done` signal.
Process {
    id: root

    signal done(string path, int width, int height)

    required property string filePath
    required property string sourceUrl

    running: false
    command: ["bash", "-c", root.buildCommand()]

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function plainPath() {
        var path = String(root.filePath || "")
        if (path.indexOf("file://") === 0)
            path = path.slice(7)
        return path
    }

    function buildCommand() {
        var path = root.shellQuote(root.plainPath())
        var url = root.shellQuote(root.sourceUrl)
        // Settings → Services → Networking user agent (dots
        // networking.userAgent; dots ImageDownloaderProcess passes it too — D-212).
        var ua = String(ShellSettings.networkingUserAgent || "").trim()
        var agentArg = ua !== "" ? "-A " + root.shellQuote(ua) + " " : ""
        return "mkdir -p \"$(dirname " + path + ")\"; [ -f " + path
            + " ] || curl -sSL " + agentArg + url + " -o " + path + " && file " + path
    }

    stdout: StdioCollector {
        id: imageSizeOutput

        waitForEnd: true
        onStreamFinished: {
            var output = String(imageSizeOutput.text || "").trim()
            var match = output.match(/(\d+)\s*x\s*(\d+)/)
            if (match) {
                root.done(root.filePath, Number(match[1]), Number(match[2]))
            }
        }
    }
}
