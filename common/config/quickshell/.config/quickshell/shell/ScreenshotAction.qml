import QtQuick
import Quickshell

// ScreenshotAction — builds the command run after a region is selected
// (dots-hyprland common/utils/ScreenshotAction.qml adapted to my-arch scripts).
//
// Actions:
//   Copy              crop the frozen screenshot and pipe it to wl-copy; when
//                     ShellSettings.screenSnipSavePath is set also save it as
//                     screenshot-YYYY-MM-DD_HH.MM.SS.png there.
//   Edit              crop and pipe it to satty -f - (RegionUseSatty) or
//                     swappy -f -.
//   Search            crop in place, then run shell/scripts/lens-search.sh
//                     (browser posts the crop to Google Lens itself).
//   CharRecognition   crop, run tesseract with ShellSettings.ocrTargetLang
//                     (falling back to every installed language), copy the
//                     text to the clipboard and notify.
//   Record            `bash ~/.config/hypr/scripts/record.sh start geometry
//                     "<x>,<y> <w>x<rh>" no`
//   RecordWithSound   same with the audio argument.
//
// x/y/width/height are given in physical pixels (already multiplied by the
// monitor scale by RegionSelection).
QtObject {
    id: root

    enum Action {
        Copy,
        Edit,
        Search,
        CharRecognition,
        Record,
        RecordWithSound
    }

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string recordScriptPath: root.home + "/.config/hypr/scripts/record.sh"
    readonly property string lensSearchScriptPath: Quickshell.shellPath("scripts/lens-search.sh")

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    function expandHome(path) {
        const p = String(path || "")
        if (p === "~")
            return root.home
        if (p.indexOf("~/") === 0)
            return root.home + p.slice(1)
        return p
    }

    function getCommand(x, y, width, height, screenshotPath, action, saveDir) {
        const rx = Math.round(x)
        const ry = Math.round(y)
        const rw = Math.max(0, Math.round(width))
        const rh = Math.max(0, Math.round(height))
        const shot = root.shellQuote(screenshotPath)
        const cropBase = `magick ${shot} -crop ${rw}x${rh}+${rx}+${ry} +repage`
        const cropToStdout = `${cropBase} -`
        const cropInPlace = `${cropBase} ${shot}`
        const cleanup = `rm -f ${shot}`
        const geometry = `${rx},${ry} ${rw}x${rh}`
        const annotationCommand = ShellSettings.regionUseSatty ? "satty -f -" : "swappy -f -"

        switch (action) {
        case ScreenshotAction.Action.Copy: {
            const save = (saveDir !== undefined && saveDir !== null && String(saveDir).trim() !== "")
                ? root.expandHome(saveDir) : ""
            if (save === "") {
                // Not saving the screenshot, just copy to clipboard.
                return ["bash", "-c", `${cropToStdout} | wl-copy && ${cleanup}`]
            }
            const saveQuoted = root.shellQuote(save)
            return ["bash", "-c",
                `mkdir -p ${saveQuoted} && `
                + `saveFileName="screenshot-$(date '+%Y-%m-%d_%H.%M.%S').png" && `
                + `savePath=${saveQuoted}"/$saveFileName" && `
                + `${cropToStdout} | tee >(wl-copy) > "$savePath" && `
                + `${cleanup} && `
                + `notify-send "Screenshot saved" "$savePath — copied to clipboard" 2>/dev/null || true`]
        }
        case ScreenshotAction.Action.Edit:
            return ["bash", "-c",
                `${cropToStdout} | ${annotationCommand} && ${cleanup}`]
        case ScreenshotAction.Action.Search: {
            const lens = root.shellQuote(root.lensSearchScriptPath)
            return ["bash", "-c",
                `${cropInPlace} && bash ${lens} ${shot} || `
                + `notify-send -a 'Google Lens' 'Image search failed' `
                + `'Could not prepare the screenshot for Google Lens'; `
                + cleanup]
        }
        case ScreenshotAction.Action.CharRecognition: {
            const lang = String(ShellSettings.ocrTargetLang || "en")
            const langQuoted = root.shellQuote(lang)
            const lines = [
                `${cropInPlace} || exit 1`,
                `lang=${langQuoted}`,
                `installed="$(tesseract --list-langs 2>/dev/null | awk 'NR>1{print $1}')"`,
                `if ! printf '%s\\n' "$installed" | grep -qx "$lang"; then`,
                `  lang="$(printf '%s\\n' "$installed" | paste -sd+ -)"`,
                `fi`,
                `text="$(tesseract ${shot} stdout -l "$lang" 2>/dev/null || true)"`,
                `if [ -n "$(printf '%s' "$text" | tr -d '[:space:]')" ]; then`,
                `  printf '%s' "$text" | wl-copy`,
                `  notify-send -a "OCR" "OCR — copied to clipboard" "$(printf '%s' "$text" | head -n 1 | cut -c1-90)" 2>/dev/null || true`,
                `else`,
                `  notify-send -a "OCR" "OCR" "No text found in the selected region" 2>/dev/null || true`,
                `fi`,
                cleanup
            ]
            return ["bash", "-c", lines.join("\n")]
        }
        case ScreenshotAction.Action.Record:
            return ["bash", root.recordScriptPath, "start", "geometry", geometry, "no"]
        case ScreenshotAction.Action.RecordWithSound:
            return ["bash", root.recordScriptPath, "start", "geometry", geometry, "audio"]
        default:
            console.warn("[Region Selector] Unknown screenshot action, skipping snip.")
            return []
        }
    }
}
