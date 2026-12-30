import QtQuick
import Quickshell
import Quickshell.Io

// Freezes one monitor to a PNG for the region selector (dots-hyprland
// TempScreenshotProcess): the file is written to the shell's temporary media
// directory and used for the frozen preview (ScreencopyView is the visual
// freeze, this file is the source for the crop/search/OCR/region detection).
Process {
    id: screenshotProc

    running: true

    property string screenshotDir: "/tmp/quickshell/media/screenshot"
    required property ShellScreen screen
    property string screenshotPath: `${screenshotDir}/image-${screen.name}`

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    command: ["bash", "-c",
        `mkdir -p ${screenshotProc.shellQuote(screenshotDir)} && `
        + `grim -o ${screenshotProc.shellQuote(String(screen.name))} `
        + screenshotProc.shellQuote(screenshotPath)]
}
