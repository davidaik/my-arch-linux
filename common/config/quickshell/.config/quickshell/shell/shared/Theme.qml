pragma Singleton

// Theme — the live design-token surface (DESIGN-2, DESIGN-4, D-18, D-19,
// D-113, D-131, D-134).
//
// Components read colours through Theme.c.<token> only; shape, spacing, type
// and motion constants come from Tokens.js. Dark is the default (D-18/D-4).
// The Phase 7 palette generator (hypr/scripts/theme-apply.sh + matugen) writes
//   ~/.cache/quickshell/palette-dark.json  and  palette-light.json
// as JSON objects with snake_case Material 3 role names under "roles" (and the
// wallpaper "vibrancy" for the D-48 auto-transparency formula); Theme merges
// them over the built-in baselines (deriving the extra surface container
// roles in Tokens.deriveRoles — D-131) and swaps the whole palette object so
// every binding updates live. Without those files the static baseline from
// Tokens.js is used.
//
// The dark/light choice is stored in ~/.config/quickshell-state/theme ("dark" or
// "light"); the control-center/provider toggle (CC-2, THEME-3) and the shell
// IPC call setDark(). A toggle interpolates the whole palette over
// Tokens.durationThemeTransition (D-226, disabled by reduceMotion).
//
// Live accessibility / appearance settings come from
// ~/.config/quickshell-state/settings.json (Phase 7, D-134):
//   fontScale (1.0 … 1.5)  — fs(px) multiplies every font size (DESIGN-17)
//   reduceMotion (bool)    — motion(ms) returns 0 durations (DESIGN-17)
//   highContrast (bool)    — contrastRoles (DESIGN-17)
//   transparency (bool)    — opaque layers when off (SETTINGS-2)
//   transparencyAuto (bool), transparencyAmount (0 … 1) — amount from the
//                            wallpaper (D-48) or set by hand (D-320)
// Runtime state lives in ~/.config/quickshell-state so the stowed
// ~/.config/quickshell stays a clean config symlink/tree.

import QtQuick
import Quickshell
import Quickshell.Io
import "Tokens.js" as Tokens

Singleton {
    id: root

    property bool isDark: true
    property var c: Tokens.darkPalette()

    // Live appearance / accessibility settings (D-134)
    property real fontScale: 1.0
    property bool reduceMotion: false
    property bool highContrast: false
    property bool transparency: true
    property bool blur: true
    property bool transparencyAuto: true
    property real transparencyAmount: Tokens.defaultBackgroundTransparency

    function fs(px) {
        return Math.round(px * fontScale)
    }

    function motion(ms) {
        return reduceMotion ? 0 : ms
    }

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string paletteDarkPath: home + "/.cache/quickshell/palette-dark.json"
    readonly property string paletteLightPath: home + "/.cache/quickshell/palette-light.json"
    readonly property string themeFilePath: home + "/.config/quickshell-state/theme"
    readonly property string settingsFilePath: home + "/.config/quickshell-state/settings.json"

    property var darkRoles: Tokens.darkRoles
    property var lightRoles: Tokens.lightRoles
    property real vibrancyDark: 0
    property real vibrancyLight: 0

    // Dark/light toggle colour transition (D-226): rebuild(true) keeps the
    // current palette as `transitionFrom` and drives `transitionProgress`
    // from 0 to 1, publishing an interpolated palette (`Tokens.lerpPalette`)
    // each frame so every bound colour fades from one theme to the other
    // instead of snapping. Respects reduceMotion (instant switch).
    property var transitionFrom: null
    property var transitionTo: null
    property real transitionProgress: 1

    onTransitionProgressChanged: {
        if (transitionTo && transitionFrom)
            c = Tokens.lerpPalette(transitionFrom, transitionTo, transitionProgress)
    }

    NumberAnimation {
        id: transitionAnim
        target: root
        property: "transitionProgress"
        from: 0
        to: 1
        duration: root.motion(Tokens.durationThemeTransition)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveStandard
    }

    function rebuild(animate) {
        var roles = isDark ? darkRoles : lightRoles
        var v = isDark ? vibrancyDark : vibrancyLight
        var autoT = transparency ? Tokens.autoBackgroundTransparency(v, !isDark) : 0
        var bgT = transparency && !transparencyAuto ? transparencyAmount : autoT
        var contentT = transparency ? Tokens.contentTransparency : 0
        var p = Tokens.buildFromRoles(roles, isDark, {
            contrast: highContrast,
            transparency: transparency,
            backgroundTransparency: bgT,
            noBlurTransparency: Math.min(bgT, autoT),
            // The settings and files windows are blurred like the panels (D-321)
            windowTransparency: blur ? bgT : Math.min(bgT, autoT),
            contentTransparency: contentT
        })
        p.backgroundTransparency = bgT
        if (animate && !reduceMotion && c) {
            // Start from the palette currently on screen (mid-transition or
            // settled) so an interrupted switch joins smoothly.
            transitionFrom = c
            transitionTo = p
            transitionProgress = 0
            transitionAnim.restart()
            return
        }
        transitionAnim.stop()
        transitionFrom = null
        transitionTo = null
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
        var merged = Tokens.mergeRoles(dark ? Tokens.darkRoles : Tokens.lightRoles, roles)
        // The matugen templates carry the documented Material 3 keywords; the
        // container/dim/bright/inverse roles are derived unless the file
        // already provides them (D-131).
        var hasContainers = roles.surface_container_lowest !== undefined
            || roles.surface_container !== undefined
            || roles.surfaceContainer !== undefined
        if (!hasContainers)
            merged = Tokens.deriveRoles(merged)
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

    function applySettingsText(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object")
            return
        if (typeof parsed.fontScale === "number" && isFinite(parsed.fontScale))
            fontScale = Math.max(0.8, Math.min(1.6, parsed.fontScale))
        if (typeof parsed.reduceMotion === "boolean")
            reduceMotion = parsed.reduceMotion
        if (typeof parsed.highContrast === "boolean")
            highContrast = parsed.highContrast
        if (typeof parsed.transparency === "boolean")
            transparency = parsed.transparency
        if (typeof parsed.blur === "boolean")
            blur = parsed.blur
        if (typeof parsed.transparencyAuto === "boolean")
            transparencyAuto = parsed.transparencyAuto
        if (typeof parsed.transparencyAmount === "number" && isFinite(parsed.transparencyAmount))
            transparencyAmount = Math.max(0, Math.min(Tokens.maxBackgroundTransparency,
                parsed.transparencyAmount))
        rebuild()
    }

    function setDark(value) {
        var next = !!value
        if (isDark === next)
            return
        isDark = next
        rebuild(true)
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
                var dark = text !== "light"
                // Skip when the file already matches the live state: our own
                // setDark() write triggers this reload, and an unconditional
                // rebuild() would cut the colour transition short (D-226).
                if (root.isDark !== dark) {
                    root.isDark = dark
                    root.rebuild(true)
                }
            }
        }
        // Reload and let onLoaded apply the fresh contents: reading text()
        // straight after reload() here could see the previous value and undo
        // a toggle made by setDark (D-184 theme-toggle test).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: settingsFile
        path: root.settingsFilePath
        preload: true
        printErrors: false
        onLoaded: root.applySettingsText(settingsFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }
}
