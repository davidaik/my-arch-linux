pragma Singleton

// ShellSettings — persisted shell, Hyprland and accessibility preferences
// (SETTINGS-1…5, DESIGN-17, D-78, D-81, Phase 7, D-134).
//
// One JSON file owned by the shell's runtime state:
//   ~/.config/quickshell-state/settings.json
    // The settings UI (settings.qml, standalone window — D-202) changes values
// through the setters below;
// each setter updates the property, writes the file and (debounced) runs
// `hypr/scripts/session-apply.sh --settings` so Hyprland input/animation/blur
// settings, the GTK/Qt appearance and the cursor size follow immediately.
// Background/clock/weather setters use save(false): they bind live in QML and
// need no Hyprland re-apply (D-201).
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
    // Clock format (SETTINGS-2, D-196 — dots Config.options.time.format):
    // "hh:mm" (24h), "h:mm ap" (12h am/pm) or "h:mm AP" (12h AM/PM).
    // clock24 stays for old settings.json files and is kept in sync.
    property string timeFormat: "hh:mm"
    // Seconds in the bar and lock clocks (dots time.secondPrecision, D-196).
    property bool secondPrecision: false
    // Time format string including seconds when secondPrecision is on.
    readonly property string clockFormat: {
        if (!secondPrecision)
            return timeFormat
        if (timeFormat === "hh:mm")
            return "hh:mm:ss"
        if (timeFormat === "h:mm ap")
            return "h:mm:ss ap"
        if (timeFormat === "h:mm AP")
            return "h:mm:ss AP"
        return timeFormat
    }
    // Screen round corner overlay (SETTINGS-2, D-195, dots-hyprland
    // appearance.fakeScreenRounding): 0 none, 1 always, 2 when not fullscreen
    // (dots default).
    property int fakeScreenRounding: 2
    // Keep the right-sidebar control center loaded while closed (dots
    // Config.options.sidebar.keepRightSidebarLoaded default true, D-204):
    // faster open at the cost of holding the content in memory.
    property bool sidebarKeepLoaded: true

    // Audio protection (SETTINGS-2, D-196 — dots Config.options.audio.
    // protection): prevents abrupt volume jumps (earbang) and caps output.
    // Values in percent.
    property bool audioProtection: false
    property int audioProtectionMaxIncrease: 10
    property int audioProtectionMaxAllowed: 99

    // Battery (SETTINGS-2, D-196 — dots Config.options.battery): full-charge
    // threshold (101 = disabled, dots default), automatic suspend at the
    // configured level and the battery sound toggle (dots sounds.battery).
    property int batteryFullThreshold: 101
    property bool batteryAutomaticSuspend: true
    property int batterySuspendThreshold: 3
    property bool batterySounds: false

    // Interface language (SETTINGS-2, D-196 — dots Config.options.language.ui):
    // "auto" follows the system locale, otherwise a locale code like "de_DE".
    property string uiLanguage: "auto"

    // Bar left logo button icon (D-186, mirrors dots Config.options.bar.
    // topLeftIcon): "distro" shows the detected distro logo (arch-symbolic),
    // otherwise a logo base name from assets/icons (`spark` → spark-symbolic).
    property string topLeftIcon: "distro"

    // Bar page parity (SETTINGS-2, D-197 — dots Config.options.bar/tray):
    // auto-hide, borderless groups, unread count, tray pin/tint, util-button
    // visibility, workspace indicator options and tooltip interaction.
    property bool barAutoHide: false
    property bool barBorderless: false
    property bool barUnreadCount: false
    property bool barTooltipsClickToShow: false
    property bool trayMonochromeIcons: true
    property bool trayInvertPinnedItems: true
    property var trayPinnedItems: ["Fcitx"]
    property bool barUtilShowScreenSnip: true
    property bool barUtilShowColorPicker: false
    property bool barUtilShowMicToggle: false
    property bool barUtilShowDarkModeToggle: true
    property bool barUtilShowPerformanceProfileToggle: false
    property bool barUtilShowScreenRecord: false
    property int workspaceShown: 10
    property bool workspaceShowAppIcons: true
    property bool workspaceMonochromeIcons: true
    property bool workspaceAlwaysShowNumbers: false
    property int workspaceShowNumberDelay: 300

    // Background page parity (SETTINGS-2, D-201 — dots Config.options.
    // background and bar.weather): parallax, clock widget (cookie/digital +
    // quote), weather widget and the weather service options. The wallpaper
    // itself is rendered by the shell's Background layer (the shell owns the
    // wallpaper instead of hyprpaper, D-201).
    property bool bgParallaxVertical: false
    property bool bgParallaxAutoVertical: false
    property bool bgParallaxEnableWorkspace: false
    property bool bgParallaxEnableSidebar: false
    property real bgParallaxWorkspaceZoom: 1.07
    property real bgParallaxWidgetsFactor: 1.2
    property bool bgClockEnable: true
    property bool bgClockShowOnlyWhenLocked: false
    property string bgClockPlacementStrategy: "leastBusy"
    property real bgClockX: 100
    property real bgClockY: 100
    property string bgClockStyle: "cookie"
    property string bgClockStyleLocked: "cookie"
    // Config-only: dots cookie.aiStyling needs Gemini; omitted from the UI
    // (user decision, D-201 — follows D-200).
    property bool bgCookieAiStyling: false
    property int bgCookieSides: 14
    property string bgCookieDialNumberStyle: "full"
    property string bgCookieHourHandStyle: "fill"
    property string bgCookieMinuteHandStyle: "medium"
    property string bgCookieSecondHandStyle: "dot"
    property string bgCookieDateStyle: "bubble"
    property bool bgCookieTimeIndicators: true
    property bool bgCookieHourMarks: false
    property bool bgCookieDateInClock: true
    property bool bgCookieConstantlyRotate: false
    property bool bgCookieUseSineCookie: false
    property bool bgDigitalAdaptiveAlignment: true
    property bool bgDigitalShowDate: true
    property bool bgDigitalAnimateChange: true
    property bool bgDigitalVertical: false
    property string bgDigitalFontFamily: "Google Sans Flex"
    property real bgDigitalFontWeight: 350
    property real bgDigitalFontSize: 90
    property real bgDigitalFontWidth: 100
    property real bgDigitalFontRoundness: 0
    property bool bgClockQuoteEnable: false
    property string bgClockQuoteText: ""
    property bool bgWeatherEnable: false
    property string bgWeatherPlacementStrategy: "free"
    property real bgWeatherX: 400
    property real bgWeatherY: 100
    property bool weatherEnableGPS: true
    property string weatherCity: ""
    property bool weatherUseUSCS: false
    property int weatherFetchInterval: 10

    // Wallpaper and OCR
    property string wallpaperDir: home + "/.local/share/wallpapers"
    property string wallpaper: ""
    property string ocrTargetLang: "en"

    // Palette generation (THEME-2, THEME-4, DESIGN-4, D-184): scheme short
    // name, optional #RRGGBB accent override and terminal colour tuning.
    property string paletteScheme: "auto"
    property string paletteAccent: ""
    property bool terminalForceDark: false
    property real terminalHarmony: 0.6
    property real terminalFgBoost: 0.35

    readonly property var paletteSchemeOptions: [
        { key: "auto", label: "Auto" },
        { key: "content", label: "Content" },
        { key: "expressive", label: "Expressive" },
        { key: "fidelity", label: "Fidelity" },
        { key: "fruit-salad", label: "Fruit salad" },
        { key: "monochrome", label: "Monochrome" },
        { key: "neutral", label: "Neutral" },
        { key: "rainbow", label: "Rainbow" },
        { key: "tonal-spot", label: "Tonal spot" }
    ]

    // Dock pins (DOCK-2…6, Phase 8, D-146): desktop entry ids in fixed order
    // (Quickshell's DesktopEntry.id, i.e. the .desktop basename without the
    // suffix). Defaults are the decided core apps from docs/what/apps.md —
    // Foot, Google Chrome (AUR, Phase 10) and Dolphin. Pins whose desktop
    // entry is not installed are skipped by the dock until the app is
    // installed (D-149).
    property var pinnedApps: ["foot", "google-chrome", "org.kde.dolphin"]

    // Low-battery warning thresholds in percent (POWER-6, D-80, Phase 9,
    // D-160): defaults 15 % (low) and 7 % (critical), configurable here in
    // settings.json (the one place — BatteryAlert.qml reads these properties).
    property int batteryLowThreshold: 15
    property int batteryCriticalThreshold: 7

    // Touchpad & keyboard (input.lua defaults: D-41 tap-to-click, D-65 natural scroll)
    property bool touchpadTapToClick: true
    property bool touchpadNaturalScroll: true
    property real sensitivity: 0
    property int repeatRate: 40
    property int repeatDelay: 300

    // True while loading the file so property assignments do not write back.
    property bool loading: false
    // Reserved for callers that poll system state while a settings UI is
    // active (the standalone settings window runs its own polling, D-202).
    property bool active: false

    function num(v, fallback, lo, hi) {
        var n = Number(v)
        if (!isFinite(n))
            return fallback
        return Math.max(lo, Math.min(hi, n))
    }

    function normalizeChoice(v, allowed, fallback) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        return allowed.indexOf(s) >= 0 ? s : fallback
    }

    function bgStylePresent(styleName, locked) {
        var style = locked ? bgClockStyleLocked : bgClockStyle
        if (!locked && bgClockShowOnlyWhenLocked)
            return false
        return style === styleName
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
        if (typeof p.timeFormat === "string") {
            timeFormat = normalizeTimeFormat(p.timeFormat)
        } else {
            timeFormat = clock24 ? "hh:mm" : "h:mm AP"
        }
        clock24 = timeFormat === "hh:mm"
        if (typeof p.secondPrecision === "boolean") secondPrecision = p.secondPrecision
        if (p.fakeScreenRounding !== undefined)
            fakeScreenRounding = Math.round(num(p.fakeScreenRounding, 2, 0, 2))
        if (typeof p.sidebarKeepLoaded === "boolean") sidebarKeepLoaded = p.sidebarKeepLoaded
        if (typeof p.audioProtection === "boolean") audioProtection = p.audioProtection
        if (p.audioProtectionMaxIncrease !== undefined)
            audioProtectionMaxIncrease = Math.round(num(p.audioProtectionMaxIncrease, 10, 0, 100))
        if (p.audioProtectionMaxAllowed !== undefined)
            audioProtectionMaxAllowed = Math.round(num(p.audioProtectionMaxAllowed, 99, 0, 154))
        if (p.batteryFullThreshold !== undefined)
            batteryFullThreshold = Math.round(num(p.batteryFullThreshold, 101, 0, 101))
        if (typeof p.batteryAutomaticSuspend === "boolean")
            batteryAutomaticSuspend = p.batteryAutomaticSuspend
        if (p.batterySuspendThreshold !== undefined)
            batterySuspendThreshold = Math.round(num(p.batterySuspendThreshold, 3, 0, 100))
        if (typeof p.batterySounds === "boolean") batterySounds = p.batterySounds
        if (typeof p.uiLanguage === "string" && p.uiLanguage.trim() !== "")
            uiLanguage = p.uiLanguage.trim()
        if (typeof p.topLeftIcon === "string") topLeftIcon = normalizeTopLeftIcon(p.topLeftIcon)
        if (typeof p.barAutoHide === "boolean") barAutoHide = p.barAutoHide
        if (typeof p.barBorderless === "boolean") barBorderless = p.barBorderless
        if (typeof p.barUnreadCount === "boolean") barUnreadCount = p.barUnreadCount
        if (typeof p.barTooltipsClickToShow === "boolean")
            barTooltipsClickToShow = p.barTooltipsClickToShow
        if (typeof p.trayMonochromeIcons === "boolean")
            trayMonochromeIcons = p.trayMonochromeIcons
        if (typeof p.trayInvertPinnedItems === "boolean")
            trayInvertPinnedItems = p.trayInvertPinnedItems
        if (p.trayPinnedItems && typeof p.trayPinnedItems.length === "number")
            trayPinnedItems = normalizeTrayPinned(p.trayPinnedItems)
        if (typeof p.barUtilShowScreenSnip === "boolean")
            barUtilShowScreenSnip = p.barUtilShowScreenSnip
        if (typeof p.barUtilShowColorPicker === "boolean")
            barUtilShowColorPicker = p.barUtilShowColorPicker
        if (typeof p.barUtilShowMicToggle === "boolean")
            barUtilShowMicToggle = p.barUtilShowMicToggle
        if (typeof p.barUtilShowDarkModeToggle === "boolean")
            barUtilShowDarkModeToggle = p.barUtilShowDarkModeToggle
        if (typeof p.barUtilShowPerformanceProfileToggle === "boolean")
            barUtilShowPerformanceProfileToggle = p.barUtilShowPerformanceProfileToggle
        if (typeof p.barUtilShowScreenRecord === "boolean")
            barUtilShowScreenRecord = p.barUtilShowScreenRecord
        if (p.workspaceShown !== undefined)
            workspaceShown = Math.round(num(p.workspaceShown, 10, 1, 30))
        if (typeof p.workspaceShowAppIcons === "boolean")
            workspaceShowAppIcons = p.workspaceShowAppIcons
        if (typeof p.workspaceMonochromeIcons === "boolean")
            workspaceMonochromeIcons = p.workspaceMonochromeIcons
        if (typeof p.workspaceAlwaysShowNumbers === "boolean")
            workspaceAlwaysShowNumbers = p.workspaceAlwaysShowNumbers
        if (p.workspaceShowNumberDelay !== undefined)
            workspaceShowNumberDelay = Math.round(num(p.workspaceShowNumberDelay, 300, 0, 1000))
        if (typeof p.bgParallaxVertical === "boolean") bgParallaxVertical = p.bgParallaxVertical
        if (typeof p.bgParallaxAutoVertical === "boolean") bgParallaxAutoVertical = p.bgParallaxAutoVertical
        if (typeof p.bgParallaxEnableWorkspace === "boolean") bgParallaxEnableWorkspace = p.bgParallaxEnableWorkspace
        if (typeof p.bgParallaxEnableSidebar === "boolean") bgParallaxEnableSidebar = p.bgParallaxEnableSidebar
        if (p.bgParallaxWorkspaceZoom !== undefined)
            bgParallaxWorkspaceZoom = Math.round(num(p.bgParallaxWorkspaceZoom, 1.07, 0.1, 2.0) * 100) / 100
        if (p.bgParallaxWidgetsFactor !== undefined)
            bgParallaxWidgetsFactor = Math.round(num(p.bgParallaxWidgetsFactor, 1.2, 0, 5) * 100) / 100
        if (typeof p.bgClockEnable === "boolean") bgClockEnable = p.bgClockEnable
        if (typeof p.bgClockShowOnlyWhenLocked === "boolean") bgClockShowOnlyWhenLocked = p.bgClockShowOnlyWhenLocked
        if (typeof p.bgClockPlacementStrategy === "string")
            bgClockPlacementStrategy = normalizeChoice(p.bgClockPlacementStrategy, ["free", "leastBusy", "mostBusy"], "leastBusy")
        if (p.bgClockX !== undefined) bgClockX = num(p.bgClockX, 100, 0, 10000)
        if (p.bgClockY !== undefined) bgClockY = num(p.bgClockY, 100, 0, 10000)
        if (typeof p.bgClockStyle === "string")
            bgClockStyle = normalizeChoice(p.bgClockStyle, ["cookie", "digital"], "cookie")
        if (typeof p.bgClockStyleLocked === "string")
            bgClockStyleLocked = normalizeChoice(p.bgClockStyleLocked, ["cookie", "digital"], "cookie")
        if (typeof p.bgCookieAiStyling === "boolean") bgCookieAiStyling = p.bgCookieAiStyling
        if (p.bgCookieSides !== undefined)
            bgCookieSides = Math.round(num(p.bgCookieSides, 14, 0, 40))
        if (typeof p.bgCookieDialNumberStyle === "string")
            bgCookieDialNumberStyle = normalizeChoice(p.bgCookieDialNumberStyle, ["none", "dots", "full", "numbers"], "full")
        if (typeof p.bgCookieHourHandStyle === "string")
            bgCookieHourHandStyle = normalizeChoice(p.bgCookieHourHandStyle, ["hide", "classic", "hollow", "fill"], "fill")
        if (typeof p.bgCookieMinuteHandStyle === "string")
            bgCookieMinuteHandStyle = normalizeChoice(p.bgCookieMinuteHandStyle, ["hide", "classic", "thin", "medium", "bold"], "medium")
        if (typeof p.bgCookieSecondHandStyle === "string")
            bgCookieSecondHandStyle = normalizeChoice(p.bgCookieSecondHandStyle, ["hide", "classic", "line", "dot"], "dot")
        if (typeof p.bgCookieDateStyle === "string")
            bgCookieDateStyle = normalizeChoice(p.bgCookieDateStyle, ["hide", "bubble", "border", "rect"], "bubble")
        if (typeof p.bgCookieTimeIndicators === "boolean") bgCookieTimeIndicators = p.bgCookieTimeIndicators
        if (typeof p.bgCookieHourMarks === "boolean") bgCookieHourMarks = p.bgCookieHourMarks
        if (typeof p.bgCookieDateInClock === "boolean") bgCookieDateInClock = p.bgCookieDateInClock
        if (typeof p.bgCookieConstantlyRotate === "boolean") bgCookieConstantlyRotate = p.bgCookieConstantlyRotate
        if (typeof p.bgCookieUseSineCookie === "boolean") bgCookieUseSineCookie = p.bgCookieUseSineCookie
        if (typeof p.bgDigitalAdaptiveAlignment === "boolean") bgDigitalAdaptiveAlignment = p.bgDigitalAdaptiveAlignment
        if (typeof p.bgDigitalShowDate === "boolean") bgDigitalShowDate = p.bgDigitalShowDate
        if (typeof p.bgDigitalAnimateChange === "boolean") bgDigitalAnimateChange = p.bgDigitalAnimateChange
        if (typeof p.bgDigitalVertical === "boolean") bgDigitalVertical = p.bgDigitalVertical
        if (typeof p.bgDigitalFontFamily === "string" && p.bgDigitalFontFamily.trim() !== "")
            bgDigitalFontFamily = p.bgDigitalFontFamily.trim()
        if (p.bgDigitalFontWeight !== undefined)
            bgDigitalFontWeight = Math.round(num(p.bgDigitalFontWeight, 350, 1, 1000))
        if (p.bgDigitalFontSize !== undefined)
            bgDigitalFontSize = Math.round(num(p.bgDigitalFontSize, 90, 50, 700))
        if (p.bgDigitalFontWidth !== undefined)
            bgDigitalFontWidth = Math.round(num(p.bgDigitalFontWidth, 100, 25, 125))
        if (p.bgDigitalFontRoundness !== undefined)
            bgDigitalFontRoundness = Math.round(num(p.bgDigitalFontRoundness, 0, 0, 100))
        if (typeof p.bgClockQuoteEnable === "boolean") bgClockQuoteEnable = p.bgClockQuoteEnable
        if (typeof p.bgClockQuoteText === "string") bgClockQuoteText = p.bgClockQuoteText
        if (typeof p.bgWeatherEnable === "boolean") bgWeatherEnable = p.bgWeatherEnable
        if (typeof p.bgWeatherPlacementStrategy === "string")
            bgWeatherPlacementStrategy = normalizeChoice(p.bgWeatherPlacementStrategy, ["free", "leastBusy", "mostBusy"], "free")
        if (p.bgWeatherX !== undefined) bgWeatherX = num(p.bgWeatherX, 400, 0, 10000)
        if (p.bgWeatherY !== undefined) bgWeatherY = num(p.bgWeatherY, 100, 0, 10000)
        if (typeof p.weatherEnableGPS === "boolean") weatherEnableGPS = p.weatherEnableGPS
        if (typeof p.weatherCity === "string") weatherCity = p.weatherCity
        if (typeof p.weatherUseUSCS === "boolean") weatherUseUSCS = p.weatherUseUSCS
        if (p.weatherFetchInterval !== undefined)
            weatherFetchInterval = Math.round(num(p.weatherFetchInterval, 10, 5, 50))
        if (typeof p.wallpaperDir === "string" && p.wallpaperDir !== "") wallpaperDir = p.wallpaperDir
        if (typeof p.wallpaper === "string") wallpaper = p.wallpaper
        if (typeof p.ocrTargetLang === "string" && p.ocrTargetLang !== "") ocrTargetLang = p.ocrTargetLang
        if (typeof p.paletteScheme === "string") paletteScheme = normalizeScheme(p.paletteScheme)
        if (typeof p.paletteAccent === "string") {
            var accent = normalizeAccent(p.paletteAccent)
            if (accent !== null) paletteAccent = accent
        }
        if (typeof p.terminalForceDark === "boolean") terminalForceDark = p.terminalForceDark
        if (p.terminalHarmony !== undefined)
            terminalHarmony = Math.round(num(p.terminalHarmony, 0.6, 0, 1) * 100) / 100
        if (p.terminalFgBoost !== undefined)
            terminalFgBoost = Math.round(num(p.terminalFgBoost, 0.35, 0, 1) * 100) / 100
        if (typeof p.touchpadTapToClick === "boolean") touchpadTapToClick = p.touchpadTapToClick
        if (typeof p.touchpadNaturalScroll === "boolean") touchpadNaturalScroll = p.touchpadNaturalScroll
        if (p.sensitivity !== undefined) sensitivity = num(p.sensitivity, 0, -1, 1)
        if (p.repeatRate !== undefined) repeatRate = Math.round(num(p.repeatRate, 40, 10, 100))
        if (p.repeatDelay !== undefined) repeatDelay = Math.round(num(p.repeatDelay, 300, 100, 1000))
        if (p.batteryLowThreshold !== undefined)
            batteryLowThreshold = Math.round(num(p.batteryLowThreshold, 15, 1, 100))
        if (p.batteryCriticalThreshold !== undefined)
            batteryCriticalThreshold = Math.round(num(p.batteryCriticalThreshold, 7, 1, 100))
        if (p.pinnedApps && typeof p.pinnedApps.length === "number") {
            var pins = []
            for (var i = 0; i < p.pinnedApps.length; i++) {
                var pin = canonicalPin(p.pinnedApps[i])
                if (pin !== "" && pins.indexOf(pin) < 0)
                    pins.push(pin)
            }
            pinnedApps = pins
        }
        loading = false
    }

    function payload() {
        return {
            paletteScheme: paletteScheme,
            paletteAccent: paletteAccent,
            terminalForceDark: terminalForceDark,
            terminalHarmony: terminalHarmony,
            terminalFgBoost: terminalFgBoost,
            transparency: transparency,
            blur: blur,
            reduceMotion: reduceMotion,
            highContrast: highContrast,
            fontScale: fontScale,
            fakeScreenRounding: fakeScreenRounding,
            sidebarKeepLoaded: sidebarKeepLoaded,
            cursorSize: cursorSize,
            clock24: clock24,
            timeFormat: timeFormat,
            secondPrecision: secondPrecision,
            audioProtection: audioProtection,
            audioProtectionMaxIncrease: audioProtectionMaxIncrease,
            audioProtectionMaxAllowed: audioProtectionMaxAllowed,
            batteryFullThreshold: batteryFullThreshold,
            batteryAutomaticSuspend: batteryAutomaticSuspend,
            batterySuspendThreshold: batterySuspendThreshold,
            batterySounds: batterySounds,
            uiLanguage: uiLanguage,
            topLeftIcon: topLeftIcon,
            barAutoHide: barAutoHide,
            barBorderless: barBorderless,
            barUnreadCount: barUnreadCount,
            barTooltipsClickToShow: barTooltipsClickToShow,
            trayMonochromeIcons: trayMonochromeIcons,
            trayInvertPinnedItems: trayInvertPinnedItems,
            trayPinnedItems: (trayPinnedItems || []).slice(),
            barUtilShowScreenSnip: barUtilShowScreenSnip,
            barUtilShowColorPicker: barUtilShowColorPicker,
            barUtilShowMicToggle: barUtilShowMicToggle,
            barUtilShowDarkModeToggle: barUtilShowDarkModeToggle,
            barUtilShowPerformanceProfileToggle: barUtilShowPerformanceProfileToggle,
            barUtilShowScreenRecord: barUtilShowScreenRecord,
            workspaceShown: workspaceShown,
            workspaceShowAppIcons: workspaceShowAppIcons,
            workspaceMonochromeIcons: workspaceMonochromeIcons,
            workspaceAlwaysShowNumbers: workspaceAlwaysShowNumbers,
            workspaceShowNumberDelay: workspaceShowNumberDelay,
            bgParallaxVertical: bgParallaxVertical,
            bgParallaxAutoVertical: bgParallaxAutoVertical,
            bgParallaxEnableWorkspace: bgParallaxEnableWorkspace,
            bgParallaxEnableSidebar: bgParallaxEnableSidebar,
            bgParallaxWorkspaceZoom: bgParallaxWorkspaceZoom,
            bgParallaxWidgetsFactor: bgParallaxWidgetsFactor,
            bgClockEnable: bgClockEnable,
            bgClockShowOnlyWhenLocked: bgClockShowOnlyWhenLocked,
            bgClockPlacementStrategy: bgClockPlacementStrategy,
            bgClockX: bgClockX,
            bgClockY: bgClockY,
            bgClockStyle: bgClockStyle,
            bgClockStyleLocked: bgClockStyleLocked,
            bgCookieAiStyling: bgCookieAiStyling,
            bgCookieSides: bgCookieSides,
            bgCookieDialNumberStyle: bgCookieDialNumberStyle,
            bgCookieHourHandStyle: bgCookieHourHandStyle,
            bgCookieMinuteHandStyle: bgCookieMinuteHandStyle,
            bgCookieSecondHandStyle: bgCookieSecondHandStyle,
            bgCookieDateStyle: bgCookieDateStyle,
            bgCookieTimeIndicators: bgCookieTimeIndicators,
            bgCookieHourMarks: bgCookieHourMarks,
            bgCookieDateInClock: bgCookieDateInClock,
            bgCookieConstantlyRotate: bgCookieConstantlyRotate,
            bgCookieUseSineCookie: bgCookieUseSineCookie,
            bgDigitalAdaptiveAlignment: bgDigitalAdaptiveAlignment,
            bgDigitalShowDate: bgDigitalShowDate,
            bgDigitalAnimateChange: bgDigitalAnimateChange,
            bgDigitalVertical: bgDigitalVertical,
            bgDigitalFontFamily: bgDigitalFontFamily,
            bgDigitalFontWeight: bgDigitalFontWeight,
            bgDigitalFontSize: bgDigitalFontSize,
            bgDigitalFontWidth: bgDigitalFontWidth,
            bgDigitalFontRoundness: bgDigitalFontRoundness,
            bgClockQuoteEnable: bgClockQuoteEnable,
            bgClockQuoteText: bgClockQuoteText,
            bgWeatherEnable: bgWeatherEnable,
            bgWeatherPlacementStrategy: bgWeatherPlacementStrategy,
            bgWeatherX: bgWeatherX,
            bgWeatherY: bgWeatherY,
            weatherEnableGPS: weatherEnableGPS,
            weatherCity: weatherCity,
            weatherUseUSCS: weatherUseUSCS,
            weatherFetchInterval: weatherFetchInterval,
            wallpaperDir: wallpaperDir,
            wallpaper: wallpaper,
            ocrTargetLang: ocrTargetLang,
            batteryLowThreshold: batteryLowThreshold,
            batteryCriticalThreshold: batteryCriticalThreshold,
            touchpadTapToClick: touchpadTapToClick,
            touchpadNaturalScroll: touchpadNaturalScroll,
            sensitivity: sensitivity,
            repeatRate: repeatRate,
            repeatDelay: repeatDelay,
            pinnedApps: (pinnedApps || []).slice()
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
    function setFakeScreenRounding(v) {
        var n = Math.round(num(v, 2, 0, 2))
        if (fakeScreenRounding === n)
            return
        fakeScreenRounding = n
        save(false)
    }
    function setSidebarKeepLoaded(v) {
        var b = !!v
        if (sidebarKeepLoaded === b)
            return
        sidebarKeepLoaded = b
        save(false)
    }
    function normalizeTimeFormat(v) {
        var s = String(v || "").trim()
        var allowed = ["hh:mm", "h:mm ap", "h:mm AP"]
        return allowed.indexOf(s) >= 0 ? s : "hh:mm"
    }
    function setTimeFormat(v) {
        var s = normalizeTimeFormat(v)
        if (timeFormat === s)
            return
        timeFormat = s
        clock24 = s === "hh:mm"
        save(false)
    }
    // Kept for older callers/settings: 24-hour clock <-> dots format choices.
    function setClock24(v) { setTimeFormat(v ? "hh:mm" : "h:mm AP") }
    function setSecondPrecision(v) {
        var on = !!v
        if (secondPrecision === on)
            return
        secondPrecision = on
        save(false)
    }
    function setAudioProtection(v) {
        var on = !!v
        if (audioProtection === on)
            return
        audioProtection = on
        save(false)
    }
    function setAudioProtectionMaxIncrease(v) {
        var n = Math.round(num(v, 10, 0, 100))
        if (audioProtectionMaxIncrease === n)
            return
        audioProtectionMaxIncrease = n
        save(false)
    }
    function setAudioProtectionMaxAllowed(v) {
        var n = Math.round(num(v, 99, 0, 154))
        if (audioProtectionMaxAllowed === n)
            return
        audioProtectionMaxAllowed = n
        save(false)
    }
    function setBatteryFullThreshold(v) {
        var n = Math.round(num(v, 101, 0, 101))
        if (batteryFullThreshold === n)
            return
        batteryFullThreshold = n
        save(false)
    }
    function setBatteryAutomaticSuspend(v) {
        var on = !!v
        if (batteryAutomaticSuspend === on)
            return
        batteryAutomaticSuspend = on
        save(false)
    }
    function setBatterySuspendThreshold(v) {
        var n = Math.round(num(v, 3, 0, 100))
        if (batterySuspendThreshold === n)
            return
        batterySuspendThreshold = n
        save(false)
    }
    function setBatterySounds(v) {
        var on = !!v
        if (batterySounds === on)
            return
        batterySounds = on
        save(false)
    }
    function setUiLanguage(v) {
        var s = String(v || "auto").trim()
        if (s === "")
            s = "auto"
        if (uiLanguage === s)
            return
        uiLanguage = s
        save(false)
    }
    function normalizeTopLeftIcon(v) {
        var s = String(v || "").trim()
        if (s === "")
            return "distro"
        return s.replace(/^\/+|\/+$/g, "")
    }
    function setTopLeftIcon(v) {
        var s = normalizeTopLeftIcon(v)
        if (topLeftIcon === s)
            return
        topLeftIcon = s
        save(false)
    }

    // --- Bar page options (SETTINGS-2, D-197) --------------------------------

    function setBarAutoHide(v) {
        var on = !!v
        if (barAutoHide === on)
            return
        barAutoHide = on
        save(false)
    }
    function setBarBorderless(v) {
        var on = !!v
        if (barBorderless === on)
            return
        barBorderless = on
        save(false)
    }
    function setBarUnreadCount(v) {
        var on = !!v
        if (barUnreadCount === on)
            return
        barUnreadCount = on
        save(false)
    }
    function setBarTooltipsClickToShow(v) {
        var on = !!v
        if (barTooltipsClickToShow === on)
            return
        barTooltipsClickToShow = on
        save(false)
    }
    function setTrayMonochromeIcons(v) {
        var on = !!v
        if (trayMonochromeIcons === on)
            return
        trayMonochromeIcons = on
        save(false)
    }
    function setTrayInvertPinnedItems(v) {
        var on = !!v
        if (trayInvertPinnedItems === on)
            return
        trayInvertPinnedItems = on
        save(false)
    }
    function normalizeTrayPinned(list) {
        var out = []
        var src = list || []
        for (var i = 0; i < src.length; i++) {
            var id = String(src[i] || "").trim()
            if (id !== "" && out.indexOf(id) < 0)
                out.push(id)
        }
        return out
    }
    function setTrayPinnedItems(list) {
        trayPinnedItems = normalizeTrayPinned(list)
        save(false)
    }
    function isTrayPinned(id) {
        return (trayPinnedItems || []).indexOf(String(id || "")) >= 0
    }
    function pinTrayItem(id) {
        var key = String(id || "")
        if (key === "" || isTrayPinned(key))
            return
        trayPinnedItems = (trayPinnedItems || []).concat([key])
        save(false)
    }
    function unpinTrayItem(id) {
        var key = String(id || "")
        if (key === "")
            return
        var next = []
        var list = trayPinnedItems || []
        for (var i = 0; i < list.length; i++) {
            if (String(list[i]) !== key)
                next.push(String(list[i]))
        }
        if (next.length === list.length)
            return
        trayPinnedItems = next
        save(false)
    }
    function toggleTrayPin(id) {
        var key = String(id || "")
        if (isTrayPinned(key))
            unpinTrayItem(key)
        else
            pinTrayItem(key)
    }
    function setBarUtilShowScreenSnip(v) {
        var on = !!v
        if (barUtilShowScreenSnip === on)
            return
        barUtilShowScreenSnip = on
        save(false)
    }
    function setBarUtilShowColorPicker(v) {
        var on = !!v
        if (barUtilShowColorPicker === on)
            return
        barUtilShowColorPicker = on
        save(false)
    }
    function setBarUtilShowMicToggle(v) {
        var on = !!v
        if (barUtilShowMicToggle === on)
            return
        barUtilShowMicToggle = on
        save(false)
    }
    function setBarUtilShowDarkModeToggle(v) {
        var on = !!v
        if (barUtilShowDarkModeToggle === on)
            return
        barUtilShowDarkModeToggle = on
        save(false)
    }
    function setBarUtilShowPerformanceProfileToggle(v) {
        var on = !!v
        if (barUtilShowPerformanceProfileToggle === on)
            return
        barUtilShowPerformanceProfileToggle = on
        save(false)
    }
    function setBarUtilShowScreenRecord(v) {
        var on = !!v
        if (barUtilShowScreenRecord === on)
            return
        barUtilShowScreenRecord = on
        save(false)
    }
    function setWorkspaceShown(v) {
        var n = Math.round(num(v, 10, 1, 30))
        if (workspaceShown === n)
            return
        workspaceShown = n
        save(false)
    }
    function setWorkspaceShowAppIcons(v) {
        var on = !!v
        if (workspaceShowAppIcons === on)
            return
        workspaceShowAppIcons = on
        save(false)
    }
    function setWorkspaceMonochromeIcons(v) {
        var on = !!v
        if (workspaceMonochromeIcons === on)
            return
        workspaceMonochromeIcons = on
        save(false)
    }
    function setWorkspaceAlwaysShowNumbers(v) {
        var on = !!v
        if (workspaceAlwaysShowNumbers === on)
            return
        workspaceAlwaysShowNumbers = on
        save(false)
    }
    function setWorkspaceShowNumberDelay(v) {
        var n = Math.round(num(v, 300, 0, 1000))
        if (workspaceShowNumberDelay === n)
            return
        workspaceShowNumberDelay = n
        save(false)
    }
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

    // --- Palette generation (THEME-2, DESIGN-4, D-184) ----------------------

    function normalizeScheme(v) {
        var s = String(v || "").trim().toLowerCase()
        if (s.indexOf("scheme-") === 0)
            s = s.substring(7)
        var allowed = ["auto", "content", "expressive", "fidelity", "fruit-salad",
            "monochrome", "neutral", "rainbow", "tonal-spot"]
        return allowed.indexOf(s) >= 0 ? s : "auto"
    }

    // Returns the normalised "#RRGGBB" ("" clears), or null when invalid.
    function normalizeAccent(v) {
        var s = String(v || "").trim()
        if (s === "" || s.toLowerCase() === "clear")
            return ""
        if (s.charAt(0) !== "#")
            s = "#" + s
        return /^#[0-9A-Fa-f]{6}$/.test(s) ? s.toUpperCase() : null
    }

    function setPaletteScheme(v) {
        var s = normalizeScheme(v)
        if (paletteScheme === s)
            return
        paletteScheme = s
        save(false)
        regeneratePalette()
    }

    function setPaletteAccent(v) {
        var accent = normalizeAccent(v)
        if (accent === null)
            return false
        if (paletteAccent !== accent) {
            paletteAccent = accent
            save(false)
            regeneratePalette()
        }
        return true
    }

    function setTerminalForceDark(v) {
        var on = !!v
        if (terminalForceDark === on)
            return
        terminalForceDark = on
        save(false)
        regeneratePalette()
    }

    function setTerminalHarmony(v) {
        var n = Math.round(num(v, 0.6, 0, 1) * 100) / 100
        if (terminalHarmony === n)
            return
        terminalHarmony = n
        save(false)
        paletteTimer.restart()
    }

    function setTerminalFgBoost(v) {
        var n = Math.round(num(v, 0.35, 0, 1) * 100) / 100
        if (terminalFgBoost === n)
            return
        terminalFgBoost = n
        save(false)
        paletteTimer.restart()
    }

    function regeneratePalette() {
        paletteTimer.restart()
    }

    function applyPaletteNow() {
        if (paletteProc.running) {
            palettePending = true
            return
        }
        paletteProc.command = ["bash", home + "/.config/hypr/scripts/theme-apply.sh", "--palette"]
        paletteProc.running = true
    }

    property bool palettePending: false

    Timer {
        id: paletteTimer
        interval: 200
        repeat: false
        onTriggered: root.applyPaletteNow()
    }

    Process {
        id: paletteProc
        onExited: {
            if (root.palettePending) {
                root.palettePending = false
                root.applyPaletteNow()
            }
        }
    }

    function setBatteryLowThreshold(v) { batteryLowThreshold = Math.round(num(v, 15, 1, 100)); save(false) }
    function setBatteryCriticalThreshold(v) { batteryCriticalThreshold = Math.round(num(v, 7, 1, 100)); save(false) }
    function setTouchpadTapToClick(v) { touchpadTapToClick = !!v; save() }

    // --- Dock pins (DOCK-4/6, Phase 8, D-146) --------------------------------

    // Pins are stored as desktop entry ids without the `.desktop` suffix
    // (Quickshell's DesktopEntry.id); a `.desktop` suffix from older state is
    // stripped so one app always has one canonical key (D-151).
    function canonicalPin(id) {
        return String(id || "").trim().replace(/\.desktop$/i, "")
    }

    function isPinned(id) {
        var key = canonicalPin(id)
        return key !== "" && (pinnedApps || []).indexOf(key) >= 0
    }

    // Append at the end when pinning (fixed order, DOCK-2/DOCK-6). Saved
    // immediately; no Hyprland or appearance side effects (save(false)).
    function pin(id) {
        var key = canonicalPin(id)
        if (key === "" || isPinned(key))
            return
        pinnedApps = (pinnedApps || []).concat([key])
        save(false)
    }

    function unpin(id) {
        var key = canonicalPin(id)
        if (key === "")
            return
        var list = pinnedApps || []
        var next = []
        for (var i = 0; i < list.length; i++) {
            if (canonicalPin(list[i]) !== key)
                next.push(String(list[i]))
        }
        if (next.length === list.length)
            return
        pinnedApps = next
        save(false)
    }

    function togglePin(id) {
        var key = canonicalPin(id)
        if (key === "")
            return
        if (isPinned(key))
            unpin(key)
        else
            pin(key)
    }

    function setPinnedApps(ids) {
        var list = ids || []
        var next = []
        for (var i = 0; i < list.length; i++) {
            var key = canonicalPin(list[i])
            if (key !== "" && next.indexOf(key) < 0)
                next.push(key)
        }
        pinnedApps = next
        save(false)
    }
    function setTouchpadNaturalScroll(v) { touchpadNaturalScroll = !!v; save() }
    function setSensitivity(v) { sensitivity = Math.round(num(v, 0, -1, 1) * 100) / 100; save() }
    function setRepeatRate(v) { repeatRate = Math.round(num(v, 40, 10, 100)); save() }
    function setRepeatDelay(v) { repeatDelay = Math.round(num(v, 300, 100, 1000)); save() }

    // --- Background page options (SETTINGS-2, D-201) ------------------------

    function setBgParallaxVertical(v) {
        var on = !!v
        if (bgParallaxVertical === on) return
        bgParallaxVertical = on
        save(false)
    }
    function setBgParallaxEnableWorkspace(v) {
        var on = !!v
        if (bgParallaxEnableWorkspace === on) return
        bgParallaxEnableWorkspace = on
        save(false)
    }
    function setBgParallaxEnableSidebar(v) {
        var on = !!v
        if (bgParallaxEnableSidebar === on) return
        bgParallaxEnableSidebar = on
        save(false)
    }
    function setBgParallaxWorkspaceZoom(v) {
        var n = Math.round(num(v, 1.07, 0.1, 2.0) * 100) / 100
        if (bgParallaxWorkspaceZoom === n) return
        bgParallaxWorkspaceZoom = n
        save(false)
    }
    function setBgClockEnable(v) {
        var on = !!v
        if (bgClockEnable === on) return
        bgClockEnable = on
        save(false)
    }
    function setBgClockShowOnlyWhenLocked(v) {
        var on = !!v
        if (bgClockShowOnlyWhenLocked === on) return
        bgClockShowOnlyWhenLocked = on
        save(false)
    }
    function setBgClockPlacementStrategy(v) {
        var s = normalizeChoice(v, ["free", "leastBusy", "mostBusy"], "leastBusy")
        if (bgClockPlacementStrategy === s) return
        bgClockPlacementStrategy = s
        save(false)
    }
    function setBgClockStyle(v) {
        var s = normalizeChoice(v, ["cookie", "digital"], "cookie")
        if (bgClockStyle === s) return
        bgClockStyle = s
        save(false)
    }
    function setBgClockStyleLocked(v) {
        var s = normalizeChoice(v, ["cookie", "digital"], "cookie")
        if (bgClockStyleLocked === s) return
        bgClockStyleLocked = s
        save(false)
    }
    function setBgClockPosition(x, y) {
        var nx = Math.round(num(x, bgClockX, 0, 10000))
        var ny = Math.round(num(y, bgClockY, 0, 10000))
        if (bgClockX === nx && bgClockY === ny) return
        bgClockX = nx
        bgClockY = ny
        save(false)
    }
    function setBgWeatherPosition(x, y) {
        var nx = Math.round(num(x, bgWeatherX, 0, 10000))
        var ny = Math.round(num(y, bgWeatherY, 0, 10000))
        if (bgWeatherX === nx && bgWeatherY === ny) return
        bgWeatherX = nx
        bgWeatherY = ny
        save(false)
    }
    function setBgCookieSides(v) {
        var n = Math.round(num(v, 14, 0, 40))
        if (bgCookieSides === n) return
        bgCookieSides = n
        save(false)
    }
    function setBgCookieDialNumberStyle(v) {
        var s = normalizeChoice(v, ["none", "dots", "full", "numbers"], "full")
        if (bgCookieDialNumberStyle === s) return
        bgCookieDialNumberStyle = s
        if (s !== "dots" && s !== "full") bgCookieHourMarks = false
        if (s === "numbers") bgCookieTimeIndicators = false
        save(false)
    }
    function setBgCookieHourHandStyle(v) {
        var s = normalizeChoice(v, ["hide", "classic", "hollow", "fill"], "fill")
        if (bgCookieHourHandStyle === s) return
        bgCookieHourHandStyle = s
        save(false)
    }
    function setBgCookieMinuteHandStyle(v) {
        var s = normalizeChoice(v, ["hide", "classic", "thin", "medium", "bold"], "medium")
        if (bgCookieMinuteHandStyle === s) return
        bgCookieMinuteHandStyle = s
        save(false)
    }
    function setBgCookieSecondHandStyle(v) {
        var s = normalizeChoice(v, ["hide", "classic", "line", "dot"], "dot")
        if (bgCookieSecondHandStyle === s) return
        bgCookieSecondHandStyle = s
        save(false)
    }
    function setBgCookieDateStyle(v) {
        var s = normalizeChoice(v, ["hide", "bubble", "border", "rect"], "bubble")
        if (bgCookieDateStyle === s) return
        bgCookieDateStyle = s
        save(false)
    }
    function setBgCookieTimeIndicators(v) {
        var on = !!v
        if (bgCookieTimeIndicators === on) return
        bgCookieTimeIndicators = on
        save(false)
    }
    function setBgCookieHourMarks(v) {
        var on = !!v
        if (bgCookieHourMarks === on) return
        if (on && bgCookieDialNumberStyle !== "dots" && bgCookieDialNumberStyle !== "full") return
        bgCookieHourMarks = on
        save(false)
    }
    function setBgCookieConstantlyRotate(v) {
        var on = !!v
        if (bgCookieConstantlyRotate === on) return
        bgCookieConstantlyRotate = on
        save(false)
    }
    function setBgCookieUseSineCookie(v) {
        var on = !!v
        if (bgCookieUseSineCookie === on) return
        bgCookieUseSineCookie = on
        save(false)
    }
    function setBgDigitalAdaptiveAlignment(v) {
        var on = !!v
        if (bgDigitalAdaptiveAlignment === on) return
        bgDigitalAdaptiveAlignment = on
        save(false)
    }
    function setBgDigitalShowDate(v) {
        var on = !!v
        if (bgDigitalShowDate === on) return
        bgDigitalShowDate = on
        save(false)
    }
    function setBgDigitalAnimateChange(v) {
        var on = !!v
        if (bgDigitalAnimateChange === on) return
        bgDigitalAnimateChange = on
        save(false)
    }
    function setBgDigitalVertical(v) {
        var on = !!v
        if (bgDigitalVertical === on) return
        bgDigitalVertical = on
        save(false)
    }
    function setBgDigitalFontFamily(v) {
        var s = String(v === undefined || v === null ? "" : v)
        if (s.trim() === "" || bgDigitalFontFamily === s) return
        bgDigitalFontFamily = s
        save(false)
    }
    function setBgDigitalFontWeight(v) {
        var n = Math.round(num(v, 350, 1, 1000))
        if (bgDigitalFontWeight === n) return
        bgDigitalFontWeight = n
        save(false)
    }
    function setBgDigitalFontSize(v) {
        var n = Math.round(num(v, 90, 50, 700))
        if (bgDigitalFontSize === n) return
        bgDigitalFontSize = n
        save(false)
    }
    function setBgDigitalFontWidth(v) {
        var n = Math.round(num(v, 100, 25, 125))
        if (bgDigitalFontWidth === n) return
        bgDigitalFontWidth = n
        save(false)
    }
    function setBgDigitalFontRoundness(v) {
        var n = Math.round(num(v, 0, 0, 100))
        if (bgDigitalFontRoundness === n) return
        bgDigitalFontRoundness = n
        save(false)
    }
    function setBgClockQuoteEnable(v) {
        var on = !!v
        if (bgClockQuoteEnable === on) return
        bgClockQuoteEnable = on
        save(false)
    }
    function setBgClockQuoteText(v) {
        var s = String(v === undefined || v === null ? "" : v)
        if (bgClockQuoteText === s) return
        bgClockQuoteText = s
        save(false)
    }
    function setBgWeatherEnable(v) {
        var on = !!v
        if (bgWeatherEnable === on) return
        bgWeatherEnable = on
        save(false)
    }
    function setBgWeatherPlacementStrategy(v) {
        var s = normalizeChoice(v, ["free", "leastBusy", "mostBusy"], "free")
        if (bgWeatherPlacementStrategy === s) return
        bgWeatherPlacementStrategy = s
        save(false)
    }
    function setWeatherEnableGPS(v) {
        var on = !!v
        if (weatherEnableGPS === on) return
        weatherEnableGPS = on
        save(false)
    }
    function setWeatherCity(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (weatherCity === s) return
        weatherCity = s
        save(false)
    }
    function setWeatherUseUSCS(v) {
        var on = !!v
        if (weatherUseUSCS === on) return
        weatherUseUSCS = on
        save(false)
    }
    function setWeatherFetchInterval(v) {
        var n = Math.round(num(v, 10, 5, 50))
        if (weatherFetchInterval === n) return
        weatherFetchInterval = n
        save(false)
    }

    // Wallpaper selection (THEME-1/2): the theme-apply script regenerates the
    // palette and writes the wallpaper path back into settings.json (in place,
    // so the FileView watcher fires); the shell's Background layer renders it
    // (D-201).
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
        // Reload and let onLoaded apply the fresh contents: reading text()
        // straight after reload() returns the previous value (queued write
        // finished without emitting loaded) and undoes a just-made selection
        // (same trap as Theme.qml themeFile, D-184; fixed in D-194).
        onFileChanged: reload()
        watchChanges: true
    }
}
