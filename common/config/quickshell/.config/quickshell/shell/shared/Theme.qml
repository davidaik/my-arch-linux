pragma Singleton

// Theme — the live design-token surface (DESIGN-2, DESIGN-4, D-18, D-19, D-113).
//
// Components read colours through Theme.c.<token> only; shape, spacing, type
// and motion constants come from Tokens.js. Dark is the default (D-18/D-4).
// Phase 7's palette generator writes
//   ~/.cache/quickshell/palette-dark.json  and  palette-light.json
// as JSON objects of Material 3 role names (e.g. "primary": "#8fcfd9");
// Theme merges them over the built-in dark/light baselines and swaps the whole
// palette object so every binding updates live. Without those files the
// static baseline from Tokens.js is used.
//
// The dark/light choice is stored in ~/.config/quickshell-state/theme ("dark" or
// "light"); the control-center/provider toggle (Phase 7) and the shell IPC
// call setDark(). Runtime state lives in ~/.config/quickshell-state so the
// stowed ~/.config/quickshell stays a clean config symlink/tree.

import QtQuick
import Quickshell
import Quickshell.Io
import "Tokens.js" as Tokens

Singleton {
    id: root

    property bool isDark: true
    property var c: Tokens.darkPalette()

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string paletteDarkPath: home + "/.cache/quickshell/palette-dark.json"
    readonly property string paletteLightPath: home + "/.cache/quickshell/palette-light.json"
    readonly property string themeFilePath: home + "/.config/quickshell-state/theme"

    property var darkRoles: Tokens.darkRoles
    property var lightRoles: Tokens.lightRoles
    property real vibrancyDark: 0
    property real vibrancyLight: 0

    function rebuild() {
        var roles = isDark ? darkRoles : lightRoles
        var p = Tokens.buildFromRoles(roles, isDark)
        var v = isDark ? vibrancyDark : vibrancyLight
        p.backgroundTransparency = Tokens.autoBackgroundTransparency(v, !isDark)
        c = p
    }

    function applyPaletteText(text, dark) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object")
            return
        var roles = parsed.roles && typeof parsed.roles === "object" ? parsed.roles : parsed
        var merged = Tokens.mergeRoles(dark ? darkRoles : lightRoles, roles)
        if (dark) {
            darkRoles = merged
            if (typeof parsed.vibrancy === "number")
                vibrancyDark = parsed.vibrancy
        } else {
            lightRoles = merged
            if (typeof parsed.vibrancy === "number")
                vibrancyLight = parsed.vibrancy
        }
        rebuild()
    }

    function setDark(value) {
        var next = !!value
        if (isDark === next)
            return
        isDark = next
        rebuild()
        if (themeFile.loaded || themeFile.text() !== undefined)
            themeFile.setText(next ? "dark\n" : "light\n")
    }

    function toggleDark() {
        setDark(!isDark)
    }

    Component.onCompleted: rebuild()

    FileView {
        id: paletteDarkFile
        path: root.paletteDarkPath
        preload: true
        onLoaded: root.applyPaletteText(paletteDarkFile.text(), true)
        onFileChanged: {
            reload()
            root.applyPaletteText(paletteDarkFile.text(), true)
        }
        watchChanges: true
    }

    FileView {
        id: paletteLightFile
        path: root.paletteLightPath
        preload: true
        onLoaded: root.applyPaletteText(paletteLightFile.text(), false)
        onFileChanged: {
            reload()
            root.applyPaletteText(paletteLightFile.text(), false)
        }
        watchChanges: true
    }

    FileView {
        id: themeFile
        path: root.themeFilePath
        preload: true
        onLoaded: {
            var text = String(themeFile.text() || "").trim().toLowerCase()
            if (text === "light" || text === "dark") {
                // Set directly: no need to write the file back on load.
                root.isDark = text !== "light"
                root.rebuild()
            }
        }
        onFileChanged: {
            reload()
            var text = String(themeFile.text() || "").trim().toLowerCase()
            if (text === "light" || text === "dark") {
                root.isDark = text !== "light"
                root.rebuild()
            }
        }
        watchChanges: true
    }
}
