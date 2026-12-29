pragma Singleton

// ShellSettings — persisted shell, Hyprland and accessibility preferences
// (SETTINGS-1…5, DESIGN-17, D-78, D-81, Phase 7, D-134).
//
// One JSON file owned by the shell's runtime state:
//   ~/.config/quickshell-state/settings.json
// The settings UI (Settings.qml) changes values through the setters below;
// each setter updates the property, writes the file and (debounced) runs
// `hypr/scripts/session-apply.sh --settings` so Hyprland input/animation/blur
// settings, the GTK/Qt appearance and the cursor size follow immediately.
// Theme.qml watches the same file for the live shell appearance/accessibility
// values (fontScale, reduceMotion, highContrast, transparency); the wallpaper
// is written by theme-apply.sh (`setWallpaper`).

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string settingsPath: stateDir + "/settings.json"

    // Shell / Hyprland preferences
    property bool transparency: true
    property bool blur: true
    property bool reduceMotion: false
    property bool highContrast: false
    property real fontScale: 1.0
    property int cursorSize: 24
    property bool clock24: true

    // Wallpaper and OCR
    property string wallpaperDir: home + "/.local/share/wallpapers"
    property string wallpaper: ""
    property string ocrTargetLang: "en"

    // Touchpad & keyboard (input.lua defaults: D-41 tap-to-click, D-65 natural scroll)
    property bool touchpadTapToClick: true
    property bool touchpadNaturalScroll: true
    property real sensitivity: 0
    property int repeatRate: 40
    property int repeatDelay: 300

    // True while loading the file so property assignments do not write back.
    property bool loading: false
    // True while the settings overlay is open (system state polling).
    property bool active: false

    function num(v, fallback, lo, hi) {
        var n = Number(v)
        if (!isFinite(n))
            return fallback
        return Math.max(lo, Math.min(hi, n))
    }

    function load(text) {
        var p = null
        try {
            p = JSON.parse(String(text || ""))
        } catch (e) {
            p = null
        }
        if (!p || typeof p !== "object")
            return
        loading = true
        if (typeof p.transparency === "boolean") transparency = p.transparency
        if (typeof p.blur === "boolean") blur = p.blur
        if (typeof p.reduceMotion === "boolean") reduceMotion = p.reduceMotion
        if (typeof p.highContrast === "boolean") highContrast = p.highContrast
        if (p.fontScale !== undefined) fontScale = num(p.fontScale, 1.0, 0.8, 1.6)
        if (p.cursorSize !== undefined) cursorSize = Math.round(num(p.cursorSize, 24, 16, 64))
        if (typeof p.clock24 === "boolean") clock24 = p.clock24
        if (typeof p.wallpaperDir === "string" && p.wallpaperDir !== "") wallpaperDir = p.wallpaperDir
        if (typeof p.wallpaper === "string") wallpaper = p.wallpaper
        if (typeof p.ocrTargetLang === "string" && p.ocrTargetLang !== "") ocrTargetLang = p.ocrTargetLang
        if (typeof p.touchpadTapToClick === "boolean") touchpadTapToClick = p.touchpadTapToClick
        if (typeof p.touchpadNaturalScroll === "boolean") touchpadNaturalScroll = p.touchpadNaturalScroll
        if (p.sensitivity !== undefined) sensitivity = num(p.sensitivity, 0, -1, 1)
        if (p.repeatRate !== undefined) repeatRate = Math.round(num(p.repeatRate, 40, 10, 100))
        if (p.repeatDelay !== undefined) repeatDelay = Math.round(num(p.repeatDelay, 300, 100, 1000))
        loading = false
    }

    function payload() {
        return {
            transparency: transparency,
            blur: blur,
            reduceMotion: reduceMotion,
            highContrast: highContrast,
            fontScale: fontScale,
            cursorSize: cursorSize,
            clock24: clock24,
            wallpaperDir: wallpaperDir,
            wallpaper: wallpaper,
            ocrTargetLang: ocrTargetLang,
            touchpadTapToClick: touchpadTapToClick,
            touchpadNaturalScroll: touchpadNaturalScroll,
            sensitivity: sensitivity,
            repeatRate: repeatRate,
            repeatDelay: repeatDelay
        }
    }

    function save(apply) {
        if (loading)
            return
        settingsFile.setText(JSON.stringify(payload(), null, 2) + "\n")
        if (apply !== false)
            applyTimer.restart()
    }

    function applyNow() {
        if (applyProc.running) {
            applyPending = true
            return
        }
        applyProc.command = ["bash", home + "/.config/hypr/scripts/session-apply.sh", "--settings"]
        applyProc.running = true
    }

    // --- Setters (settings UI) ----------------------------------------------
    function setTransparency(v) { transparency = !!v; save() }
    function setBlur(v) { blur = !!v; save() }
    function setReduceMotion(v) { reduceMotion = !!v; save() }
    function setHighContrast(v) { highContrast = !!v; save() }
    function setFontScale(v) { fontScale = Math.round(num(v, 1.0, 0.8, 1.6) * 100) / 100; save() }
    function setCursorSize(v) { cursorSize = Math.round(num(v, 24, 16, 64)); save() }
    function setClock24(v) { clock24 = !!v; save(false) }
    function setOcrTargetLang(v) {
        var lang = String(v || "").trim().toLowerCase()
        if (lang === "")
            lang = "en"
        ocrTargetLang = lang
        save(false)
    }
    function setWallpaperDir(v) {
        // Settings offers "~/Pictures/Wallpapers" as the placeholder but the
        // selector's `sh -d` test does not expand ~, so expand it here
        // (THEME-4, D-143).
        var dir = String(v || "").trim()
        if (dir === "~")
            dir = home
        else if (dir.indexOf("~/") === 0)
            dir = home + dir.slice(1)
        if (dir === "")
            dir = home + "/.local/share/wallpapers"
        dir = dir.replace(/\/+$/, "") || "/"
        wallpaperDir = dir
        save(false)
    }
    function setTouchpadTapToClick(v) { touchpadTapToClick = !!v; save() }
    function setTouchpadNaturalScroll(v) { touchpadNaturalScroll = !!v; save() }
    function setSensitivity(v) { sensitivity = Math.round(num(v, 0, -1, 1) * 100) / 100; save() }
    function setRepeatRate(v) { repeatRate = Math.round(num(v, 40, 10, 100)); save() }
    function setRepeatDelay(v) { repeatDelay = Math.round(num(v, 300, 100, 1000)); save() }

    // Wallpaper selection (THEME-1/2): the theme-apply script sets hyprpaper,
    // regenerates the palette and writes the wallpaper path back into
    // settings.json (in place, so the FileView watcher fires).
    function setWallpaper(path) {
        var wp = String(path || "")
        if (wp === "" || wp === wallpaper)
            return
        wallpaper = wp
        if (wallpaperProc.running) {
            wallpaperPending = wp
            return
        }
        wallpaperProc.command = ["bash", home + "/.config/hypr/scripts/theme-apply.sh", wp]
        wallpaperProc.running = true
    }

    property bool applyPending: false
    property string wallpaperPending: ""

    Timer {
        id: applyTimer
        interval: 250
        repeat: false
        onTriggered: root.applyNow()
    }

    Process {
        id: applyProc
        onExited: {
            if (root.applyPending) {
                root.applyPending = false
                root.applyNow()
            }
        }
    }

    Process {
        id: wallpaperProc
        onExited: {
            if (root.wallpaperPending !== "") {
                var next = root.wallpaperPending
                root.wallpaperPending = ""
                root.setWallpaper(next)
            }
        }
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        preload: true
        printErrors: false
        // In-place writes so Theme's FileView watcher on the same file fires.
        atomicWrites: false
        onLoaded: root.load(settingsFile.text())
        onFileChanged: {
            reload()
            root.load(settingsFile.text())
        }
        watchChanges: true
    }
}
