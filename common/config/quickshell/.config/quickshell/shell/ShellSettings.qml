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
import "shared/Tokens.js" as Tokens

Singleton {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string settingsPath: stateDir + "/settings.json"

    // Shell / Hyprland preferences
    property bool transparency: true
    // Amount from the wallpaper, or by hand as 0 … 1 (D-320).
    property bool transparencyAuto: true
    property real transparencyAmount: Tokens.defaultBackgroundTransparency
    property bool blur: true
    // Hyprland decoration.blur.size, 1 … 20 (D-322)
    property int blurSize: 10
    // Behind translucent panels: blurred windows instead of only the wallpaper
    // (D-319; Hyprland decoration.blur.xray = !blurWindows).
    property bool blurWindows: false
    // How the Settings window opens: "floating" | "tiling" (D-323). Applied as
    // a Hyprland window rule by session-apply.sh.
    property string settingsWindowMode: "floating"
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

    // Interface tab parity (SETTINGS-2, D-205 — dots InterfaceConfig.qml
    // and Config.options keys; dots defaults unless noted).

    // Cheat sheet (dots cheatsheet.*)
    property string cheatsheetSuperKey: ""
    property bool cheatsheetUseMacSymbol: false
    property bool cheatsheetUseFnSymbol: false
    property bool cheatsheetUseMouseSymbol: false
    property bool cheatsheetSplitButtons: false
    property int cheatsheetKeyFontSize: 13
    property int cheatsheetCommentFontSize: 13

    // Dock (dots dock.*). dockEnable defaults true to keep the existing
    // DOCK-1…7 dock visible (deviation from dots' false, recorded in D-205).
    property bool dockEnable: true
    property bool dockHoverToReveal: true
    property bool dockPinnedOnStartup: false
    property bool dockMonochromeIcons: true
    // App launcher (LAUNCH-3, LAUNCH-7…12, D-351…D-354)
    property string launcherStyle: "shelf" // "shelf" | "stage"
    property string launcherLayout: "list" // "list" | "grid"
    property bool launcherShowRecent: true
    property int launcherRecentCount: 6 // 4 … 8
    property bool launcherRankByUsage: true
    property bool launcherShowWindows: true
    property bool launcherBlurBackground: false // Shelf, D-355
    property var launcherHiddenApps: [] // desktop entry ids

    // Lock screen (dots lock.*)
    property bool lockUseHyprlock: false
    property bool lockLaunchOnStartup: false
    property bool lockRequirePasswordToPower: false
    property bool lockUnlockKeyring: true
    property bool lockMaterialShapeChars: true
    // Lock screen design (D-336): "horizon" or "cookie".
    readonly property var lockDesigns: ["horizon", "cookie"]
    property string lockDesign: "horizon"
    // Background per design, so that switching back keeps what was set: only
    // the values that differ from lockLookDefaults. source: "screenshot",
    // "wallpaper", "image" (path in `image`) or "color"; dim is 0 … 90 %.
    property var lockLooks: ({})
    readonly property var lockSources: ["screenshot", "wallpaper", "image", "color"]
    readonly property var lockLookDefaults: ({
        horizon: { source: "wallpaper", image: "", blur: false, dim: 0 },
        cookie: { source: "wallpaper", image: "", blur: false, dim: 0 }
    })
    readonly property var lockLook: lockLookFor(lockDesign)
    property bool lockShowDate: true
    property bool lockShowUser: true
    property bool lockShowLayout: true
    property bool lockShowBattery: true
    property bool lockShowPower: true
    property real lockBlurExtraZoom: 1.1

    // Notifications (dots notifications.*)
    property int notifTimeout: 7000
    property bool notifForceMonitorEnable: false
    property string notifForceMonitorName: ""

    // Widget overlay, crosshair and floating image (dots overlay.*,
    // crosshair.*)
    property bool overlayOpeningZoomAnimation: true
    property bool overlayDarkenScreen: true
    property real overlayClickthroughOpacity: 0.8
    property string crosshairCode: "0;P;d;1;0l;10;0o;2;1b;0"
    property string overlayFloatingImageSource: "https://media.tenor.com/H5U5bJzj3oAAAAAi/kukuru.gif"
    property real overlayFloatingImageScale: 0.5

    // Region selector and screen snip (dots regionSelector.*, screenSnip.*,
    // search.imageSearch.useCircleSelection)
    property bool regionTargetWindows: true
    property bool regionTargetLayers: false
    property bool regionTargetContent: true
    property bool regionTargetShowLabel: false
    property real regionTargetOpacity: 0.3
    property real regionContentRegionOpacity: 0.8
    property int regionSelectionPadding: 5
    property bool regionShowAimLines: true
    property int regionCircleStrokeWidth: 6
    property int regionCirclePadding: 10
    property bool regionUseSatty: false
    property bool regionSearchUseCircleSelection: false
    property string screenSnipSavePath: ""

    // Sidebars (dots sidebar.*, excluding AI/booru)
    property bool sidebarTranslatorEnable: false
    property string translatorSourceLanguage: "auto"
    property string translatorTargetLanguage: "auto"
    property string sidebarQuickTogglesStyle: "android"
    // D-224: 4 columns by default (user choice; dots defaults to 5).
    property int sidebarQuickTogglesColumns: 4
    property var sidebarQuickToggles: [
        { "size": 2, "type": "network" },
        { "size": 2, "type": "bluetooth" },
        { "size": 1, "type": "dnd" },
        { "size": 1, "type": "mic" },
        { "size": 2, "type": "audio" },
        { "size": 1, "type": "darkMode" },
        { "size": 1, "type": "wallpaper" }
    ]
    property bool sidebarQuickSlidersEnable: true
    property bool sidebarQuickSlidersShowBrightness: true
    property bool sidebarQuickSlidersShowVolume: true
    property bool sidebarQuickSlidersShowMic: false

    // Night light / eye protection (D-227 — dots Config.options.light.night.*
    // and light.antiFlashbang.enable, same defaults: automatic on 19:00–06:30
    // at 5000 K, brightness adjustment off).
    property bool nightLightAutomatic: true
    property string nightLightFrom: "19:00"
    property string nightLightTo: "06:30"
    property int nightLightColorTemperature: 5000
    property bool antiFlashbangBrightness: false

    // On-screen keyboard (D-227 — dots Config.options.osk.*).
    property string oskLayout: "English (US)"
    property bool oskPinnedOnStartup: false
    property bool cornerOpenEnable: true
    property bool cornerOpenBottom: false
    property bool cornerOpenValueScroll: true
    property bool cornerOpenClickless: false
    property bool cornerOpenClicklessCornerEnd: true
    property int cornerOpenClicklessCornerVerticalOffset: 1
    property bool cornerOpenVisualize: false
    property int cornerOpenRegionWidth: 250
    property int cornerOpenRegionHeight: 5

    // On-screen display timeout (dots osd.timeout)
    property int osdTimeout: 1000

    // Overview (dots overview.*)
    property bool overviewEnable: true
    property bool overviewCenterIcons: true
    property real overviewScale: 0.18
    property int overviewRows: 2
    property int overviewColumns: 5
    property bool overviewOrderRightLeft: false
    property bool overviewOrderBottomUp: false

    // Wallpaper selector (dots wallpaperSelector.useSystemFileDialog)
    property bool wallpaperSelectorUseSystemFileDialog: false

    // Fonts (dots appearance.fonts.*)
    property string fontMainFamily: "Google Sans Flex"
    property string fontNumbersFamily: "Google Sans Flex"
    property string fontTitleFamily: "Google Sans Flex"
    property string fontMonospaceFamily: "JetBrains Mono NF"
    property string fontIconNerdFamily: "JetBrains Mono NF"
    property string fontReadingFamily: "Readex Pro"
    property string fontExpressiveFamily: "Space Grotesk"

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
    // Border of the float surface and the islands (D-325)
    property bool barBorder: false
    // Islands in the size of the Float groups (D-331)
    property bool barCompactIslands: false
    property bool barUnreadCount: false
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
    property string bgClockPlacementStrategy: "leastBusy"
    property real bgClockX: 100
    property real bgClockY: 100
    property string bgClockStyle: "cookie"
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

    // Services page parity with dots ServicesConfig.qml (D-212). Network,
    // resource-polling, save-path and search preferences; defaults match dots
    // Config.options (networking.userAgent, resources.updateInterval,
    // screenRecord.savePath, screenSnip.savePath, search.*). AI was added by
    // D-215; Music Recognition is skipped (no backing service — D-212).
    property string networkingUserAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36'
    property int resourcesUpdateInterval: 3000
    // screenRecordSavePath defaults to the existing REC-2 output directory
    // (dots defaults to ~/Videos; deliberate deviation, D-212).
    property string screenRecordSavePath: home + "/Videos/Recordings"
    property bool searchSloppy: false
    property string searchPrefixAction: "/"
    property string searchPrefixClipboard: ";"
    property string searchPrefixEmojis: ":"
    property string searchPrefixMath: "="
    property string searchPrefixShellCommand: "$"
    property string searchPrefixWebSearch: "?"
    property string searchEngineBaseUrl: "https://www.google.com/search?q="
    // dots search.excludedSites (config-only, not exposed by ServicesConfig).
    property var searchExcludedSites: ["quora.com", "facebook.com"]

    // AI chat (dots config.json ai.systemPrompt/tool/extraModels, policies.ai
    // and Persistent states.ai.model/temperature; D-215). Persisted here in
    // settings.json instead of dots' config.json + states.json.
    // `aiChatPolicy`: 0 No | 1 Yes | 2 Local only (dots default 1 = Yes) —
    // gates the left-sidebar AI Chat tab and online models.
    property int aiChatPolicy: 1
    property string aiSystemPrompt: "## Style\n- Use casual tone, don't be formal!\n- Always be brief and to the point, unless asked otherwise\n- Don't repeat the user's question\n- Be approachable: Avoid using overly complicated, domain-specific terms and provide analogies when asked to explain a concept\n\n## Context (ignore when irrelevant)\n- You are a helpful and inspiring sidebar assistant on a {DISTRO} Linux system\n- Desktop environment: {DE}\n- Current date & time: {DATETIME}\n- Focused app: {WINDOWCLASS}\n\n## Presentation\n- Use Markdown features in your response: \n  - **Bold** text to **highlight keywords** in your response\n  - **Split long information into small sections** with h2 headers and a relevant emoji at the start of it (for example `## 🐧 Linux`). Bullet points are preferred over long paragraphs, unless you're offering writing support or instructed otherwise by the user.\n- Asked to compare different options? You should firstly use a table to compare the main aspects, then elaborate or include relevant comments from online forums *after* the table. Make sure to provide a final recommendation for the user's use case!\n- Use LaTeX formatting for mathematical and scientific notations whenever appropriate. Enclose all LaTeX '$$' delimiters. NEVER generate LaTeX code in a latex block unless the user explicitly asks for it. DO NOT use LaTeX for regular documents (resumes, letters, essays, CVs, etc.).\n\nThanks!\n"
    property string aiTool: "functions"
    // dots ai.extraModels (config-only): custom OpenAI-compatible models.
    property var aiExtraModels: [
        {
            "api_format": "openai",
            "description": "This is a custom model. Edit the config to add more! | Anyway, this is DeepSeek R1 Distill LLaMA 70B",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "homepage": "https://openrouter.ai/deepseek/deepseek-r1-distill-llama-70b:free",
            "icon": "spark-symbolic",
            "key_get_link": "https://openrouter.ai/settings/keys",
            "key_id": "openrouter",
            "model": "deepseek/deepseek-r1-distill-llama-70b:free",
            "name": "Custom: DS R1 Dstl. LLaMA 70B",
            "requires_key": true
        }
    ]
    property string aiModel: "gemini-helium"
    property real aiTemperature: 0.5

    // Wallpaper and OCR (OCR target language is config-only since D-212 — the
    // OCR & translation section was removed from the Services page).
    property string wallpaperDir: home + "/.local/share/wallpapers"
    property string wallpaper: ""
    property string ocrTargetLang: "en"

    // Palette generation (THEME-2, THEME-4, DESIGN-4, D-184, D-213): scheme
    // short name, optional #RRGGBB accent override and terminal colour tuning.
    // The enable switches mirror dots-hyprland AdvancedConfig
    // (appearance.wallpaperTheming.enableAppsAndShell / enableTerminal);
    // harmonizeThreshold is the same dot default (100). Phase 12 (D-248/
    // FILES-64) removed the Qt apps switch with the KDE/Qt theming stack.
    property string paletteScheme: "auto"
    property string paletteAccent: ""
    property bool enableAppsAndShell: true
    property bool enableTerminal: true
    property bool terminalForceDark: false
    property real terminalHarmony: 0.6
    property real terminalHarmonizeThreshold: 100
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

    // Dock pins (DOCK-2…6, Phase 8, D-146; amended by D-252/FILES-59): desktop
    // entry ids in fixed order (Quickshell's DesktopEntry.id, i.e. the
    // .desktop basename without the suffix). Defaults are the decided core
    // apps from docs/what/apps.md — Foot, Google Chrome (AUR, Phase 10) and
    // Files (replaces org.kde.dolphin in slice 12g). Pins whose desktop entry
    // is not installed are skipped by the dock (D-149).
    property var pinnedApps: ["foot", "google-chrome", "files"]

    // Files surface preferences (FILES-56, FILES-57, D-282, D-283): settings
    // live in settings.json (shown inside the Files window); runtime state
    // (bookmarks, starred, per-view zoom, sort overrides) is in FilesState /
    // ~/.config/quickshell-state/files-state.json.
    property string filesDefaultView: "grid"
    property bool filesSingleClickOpen: false
    property string filesSortKey: "name"
    property bool filesSortReverse: false
    property bool filesFoldersFirst: true
    property bool filesShowHidden: false
    property string filesDateFormat: "iso"
    // File and folder art: "default" (drawn from the palette) | "system"
    // (the desktop icon theme) — D-301.
    property string filesIconStyle: "default"
    // How the Files window opens: "floating" | "tiling" — D-303. Also read by
    // files-open.sh, which sets the Hyprland window rule before launch.
    property string filesWindowMode: "floating"
    property bool filesSidebarHome: true
    property bool filesSidebarXdg: true
    property bool filesSidebarBookmarks: true
    property bool filesSidebarTrash: true
    property bool filesSidebarDevices: true
    property bool filesSidebarRecent: true
    property bool filesSidebarStarred: true
    property bool filesThumbnails: true
    property bool filesPreviewPane: true
    property bool filesConfirmTrash: false
    property bool filesConfirmDelete: true
    property bool filesConfirmEmptyTrash: true
    property string filesTerminalCommand: "foot -d"
    property var filesListColumns: ["name", "size", "modified"]
    property var filesGridCaptions: ["name"]

    // Low-battery warning thresholds in percent (POWER-6, D-80, Phase 9,
    // D-160): defaults 15 % (low) and 7 % (critical), configurable here in
    // settings.json (the one place — BatteryAlert.qml reads these properties).
    property int batteryLowThreshold: 15
    property int batteryCriticalThreshold: 7

    // Settings → Power (POWER-7…9, IDLE-13/14, D-342). Ac = plugged in. Idle
    // timeouts in seconds, 0 = never; read from settings.json by
    // idle-apply.sh. lidCloseAction and powerButtonAction are read by lid.sh
    // and power-button.sh. Profiles are applied by PowerPolicy.qml.
    readonly property var powerProfiles: ["keep", "power-saver", "balanced", "performance"]
    property string powerProfileAc: "keep"
    property string powerProfileBattery: "keep"
    property bool powerSaverOnLow: false
    property int powerSaverThreshold: 20
    property int idleScreenOffAc: 120
    property int idleLockAc: 300
    property int idleSuspendAc: 900
    property int idleScreenOffBattery: 120
    property int idleLockBattery: 300
    property int idleSuspendBattery: 900
    readonly property var idleTimeoutKeys: ["idleScreenOffAc", "idleLockAc", "idleSuspendAc",
        "idleScreenOffBattery", "idleLockBattery", "idleSuspendBattery"]
    readonly property var lidCloseActions: ["suspend", "lock", "screenOff", "nothing"]
    property string lidCloseAction: "suspend"
    readonly property var powerButtonActions: ["suspend", "lock", "session", "poweroff", "nothing"]
    property string powerButtonAction: "suspend"

    // Touchpad & keyboard (input.lua defaults: D-41 tap-to-click, D-65 natural scroll)
    property bool touchpadTapToClick: true
    property bool touchpadNaturalScroll: true
    property real sensitivity: 0
    property int repeatRate: 40
    property int repeatDelay: 300

    // True while loading the file so property assignments do not write back.
    property bool loading: false
    // True once settings.json was read (or does not exist yet). Nothing is
    // written before that, so a failed read never replaces the file with
    // defaults (D-307).
    property bool loaded: false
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

    function load(text) {
        var p = null
        try {
            p = JSON.parse(String(text || ""))
        } catch (e) {
            p = null
        }
        if (!p || typeof p !== "object")
            return false
        loading = true
        if (typeof p.transparency === "boolean") transparency = p.transparency
        if (typeof p.transparencyAuto === "boolean") transparencyAuto = p.transparencyAuto
        if (p.transparencyAmount !== undefined)
            transparencyAmount = normalizeTransparencyAmount(p.transparencyAmount)
        if (typeof p.blur === "boolean") blur = p.blur
        if (p.blurSize !== undefined) blurSize = Math.round(num(p.blurSize, 10, 1, 20))
        if (typeof p.blurWindows === "boolean") blurWindows = p.blurWindows
        if (["floating", "tiling"].indexOf(p.settingsWindowMode) >= 0)
            settingsWindowMode = p.settingsWindowMode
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
        if (typeof p.cheatsheetSuperKey === "string" && p.cheatsheetSuperKey !== "") cheatsheetSuperKey = p.cheatsheetSuperKey
        if (typeof p.cheatsheetUseMacSymbol === "boolean") cheatsheetUseMacSymbol = p.cheatsheetUseMacSymbol
        if (typeof p.cheatsheetUseFnSymbol === "boolean") cheatsheetUseFnSymbol = p.cheatsheetUseFnSymbol
        if (typeof p.cheatsheetUseMouseSymbol === "boolean") cheatsheetUseMouseSymbol = p.cheatsheetUseMouseSymbol
        if (typeof p.cheatsheetSplitButtons === "boolean") cheatsheetSplitButtons = p.cheatsheetSplitButtons
        if (p.cheatsheetKeyFontSize !== undefined) cheatsheetKeyFontSize = Math.round(num(p.cheatsheetKeyFontSize, 13, 8, 30))
        if (p.cheatsheetCommentFontSize !== undefined) cheatsheetCommentFontSize = Math.round(num(p.cheatsheetCommentFontSize, 13, 8, 30))
        if (typeof p.dockEnable === "boolean") dockEnable = p.dockEnable
        if (typeof p.dockHoverToReveal === "boolean") dockHoverToReveal = p.dockHoverToReveal
        if (typeof p.dockPinnedOnStartup === "boolean") dockPinnedOnStartup = p.dockPinnedOnStartup
        if (typeof p.dockMonochromeIcons === "boolean") dockMonochromeIcons = p.dockMonochromeIcons
        launcherStyle = normalizeChoice(p.launcherStyle, ["shelf", "stage"], launcherStyle)
        launcherLayout = normalizeChoice(p.launcherLayout, ["list", "grid"], launcherLayout)
        if (typeof p.launcherShowRecent === "boolean") launcherShowRecent = p.launcherShowRecent
        if (p.launcherRecentCount !== undefined)
            launcherRecentCount = Math.round(num(p.launcherRecentCount, 6, 4, 8))
        if (typeof p.launcherRankByUsage === "boolean") launcherRankByUsage = p.launcherRankByUsage
        if (typeof p.launcherShowWindows === "boolean") launcherShowWindows = p.launcherShowWindows
        if (typeof p.launcherBlurBackground === "boolean") launcherBlurBackground = p.launcherBlurBackground
        if (Array.isArray(p.launcherHiddenApps))
            launcherHiddenApps = p.launcherHiddenApps.map(String)
        if (typeof p.lockUseHyprlock === "boolean") lockUseHyprlock = p.lockUseHyprlock
        if (typeof p.lockLaunchOnStartup === "boolean") lockLaunchOnStartup = p.lockLaunchOnStartup
        if (typeof p.lockRequirePasswordToPower === "boolean") lockRequirePasswordToPower = p.lockRequirePasswordToPower
        if (typeof p.lockUnlockKeyring === "boolean") lockUnlockKeyring = p.lockUnlockKeyring
        if (typeof p.lockMaterialShapeChars === "boolean") lockMaterialShapeChars = p.lockMaterialShapeChars
        if (typeof p.lockDesign === "string")
            lockDesign = normalizeChoice(p.lockDesign, lockDesigns, "horizon")
        if (p.lockLooks && typeof p.lockLooks === "object")
            lockLooks = normalizeLockLooks(p.lockLooks)
        if (typeof p.lockShowDate === "boolean") lockShowDate = p.lockShowDate
        if (typeof p.lockShowUser === "boolean") lockShowUser = p.lockShowUser
        if (typeof p.lockShowLayout === "boolean") lockShowLayout = p.lockShowLayout
        if (typeof p.lockShowBattery === "boolean") lockShowBattery = p.lockShowBattery
        if (typeof p.lockShowPower === "boolean") lockShowPower = p.lockShowPower
        if (p.lockBlurExtraZoom !== undefined)
            lockBlurExtraZoom = Math.round(num(p.lockBlurExtraZoom, 1.1, 0.01, 1.5) * 100) / 100
        if (p.notifTimeout !== undefined) notifTimeout = Math.round(num(p.notifTimeout, 7000, 1000, 60000))
        if (typeof p.notifForceMonitorEnable === "boolean") notifForceMonitorEnable = p.notifForceMonitorEnable
        if (typeof p.notifForceMonitorName === "string") notifForceMonitorName = p.notifForceMonitorName
        if (typeof p.overlayOpeningZoomAnimation === "boolean") overlayOpeningZoomAnimation = p.overlayOpeningZoomAnimation
        if (typeof p.overlayDarkenScreen === "boolean") overlayDarkenScreen = p.overlayDarkenScreen
        if (p.overlayClickthroughOpacity !== undefined)
            overlayClickthroughOpacity = Math.round(num(p.overlayClickthroughOpacity, 0.8, 0, 1) * 100) / 100
        if (typeof p.crosshairCode === "string") crosshairCode = p.crosshairCode
        if (typeof p.overlayFloatingImageSource === "string") overlayFloatingImageSource = p.overlayFloatingImageSource
        if (p.overlayFloatingImageScale !== undefined)
            overlayFloatingImageScale = Math.round(num(p.overlayFloatingImageScale, 0.5, 0.1, 5.0) * 100) / 100
        if (typeof p.regionTargetWindows === "boolean") regionTargetWindows = p.regionTargetWindows
        if (typeof p.regionTargetLayers === "boolean") regionTargetLayers = p.regionTargetLayers
        if (typeof p.regionTargetContent === "boolean") regionTargetContent = p.regionTargetContent
        if (typeof p.regionTargetShowLabel === "boolean") regionTargetShowLabel = p.regionTargetShowLabel
        if (p.regionTargetOpacity !== undefined)
            regionTargetOpacity = Math.round(num(p.regionTargetOpacity, 0.3, 0, 1) * 100) / 100
        if (p.regionContentRegionOpacity !== undefined)
            regionContentRegionOpacity = Math.round(num(p.regionContentRegionOpacity, 0.8, 0, 1) * 100) / 100
        if (p.regionSelectionPadding !== undefined) regionSelectionPadding = Math.round(num(p.regionSelectionPadding, 5, 0, 100))
        if (typeof p.regionShowAimLines === "boolean") regionShowAimLines = p.regionShowAimLines
        if (p.regionCircleStrokeWidth !== undefined) regionCircleStrokeWidth = Math.round(num(p.regionCircleStrokeWidth, 6, 1, 20))
        if (p.regionCirclePadding !== undefined) regionCirclePadding = Math.round(num(p.regionCirclePadding, 10, 0, 100))
        if (typeof p.regionUseSatty === "boolean") regionUseSatty = p.regionUseSatty
        if (typeof p.regionSearchUseCircleSelection === "boolean") regionSearchUseCircleSelection = p.regionSearchUseCircleSelection
        if (typeof p.screenSnipSavePath === "string") screenSnipSavePath = p.screenSnipSavePath
        if (typeof p.sidebarTranslatorEnable === "boolean") sidebarTranslatorEnable = p.sidebarTranslatorEnable
        if (typeof p.translatorSourceLanguage === "string" && p.translatorSourceLanguage.trim() !== "") translatorSourceLanguage = p.translatorSourceLanguage.trim()
        if (typeof p.translatorTargetLanguage === "string" && p.translatorTargetLanguage.trim() !== "") translatorTargetLanguage = p.translatorTargetLanguage.trim()
        if (typeof p.sidebarQuickTogglesStyle === "string")
            sidebarQuickTogglesStyle = normalizeChoice(p.sidebarQuickTogglesStyle, ["classic", "android"], "android")
        if (p.sidebarQuickTogglesColumns !== undefined)
            sidebarQuickTogglesColumns = Math.round(num(p.sidebarQuickTogglesColumns, 4, 1, 8))
        if (Array.isArray(p.sidebarQuickToggles)) sidebarQuickToggles = normalizeQuickToggles(p.sidebarQuickToggles)
        if (typeof p.sidebarQuickSlidersEnable === "boolean") sidebarQuickSlidersEnable = p.sidebarQuickSlidersEnable
        if (typeof p.sidebarQuickSlidersShowBrightness === "boolean") sidebarQuickSlidersShowBrightness = p.sidebarQuickSlidersShowBrightness
        if (typeof p.sidebarQuickSlidersShowVolume === "boolean") sidebarQuickSlidersShowVolume = p.sidebarQuickSlidersShowVolume
        if (typeof p.sidebarQuickSlidersShowMic === "boolean") sidebarQuickSlidersShowMic = p.sidebarQuickSlidersShowMic
        if (typeof p.nightLightAutomatic === "boolean") nightLightAutomatic = p.nightLightAutomatic
        if (typeof p.nightLightFrom === "string"
            && /^[0-9]{1,2}:[0-9]{2}$/.test(p.nightLightFrom.trim()))
            nightLightFrom = p.nightLightFrom.trim()
        if (typeof p.nightLightTo === "string"
            && /^[0-9]{1,2}:[0-9]{2}$/.test(p.nightLightTo.trim()))
            nightLightTo = p.nightLightTo.trim()
        if (p.nightLightColorTemperature !== undefined)
            nightLightColorTemperature = Math.round(num(p.nightLightColorTemperature, 5000, 1200, 6500))
        if (typeof p.antiFlashbangBrightness === "boolean") antiFlashbangBrightness = p.antiFlashbangBrightness
        if (typeof p.oskLayout === "string" && p.oskLayout.trim() !== "") oskLayout = p.oskLayout.trim()
        if (typeof p.oskPinnedOnStartup === "boolean") oskPinnedOnStartup = p.oskPinnedOnStartup
        if (typeof p.cornerOpenEnable === "boolean") cornerOpenEnable = p.cornerOpenEnable
        if (typeof p.cornerOpenBottom === "boolean") cornerOpenBottom = p.cornerOpenBottom
        if (typeof p.cornerOpenValueScroll === "boolean") cornerOpenValueScroll = p.cornerOpenValueScroll
        if (typeof p.cornerOpenClickless === "boolean") cornerOpenClickless = p.cornerOpenClickless
        if (typeof p.cornerOpenClicklessCornerEnd === "boolean") cornerOpenClicklessCornerEnd = p.cornerOpenClicklessCornerEnd
        if (p.cornerOpenClicklessCornerVerticalOffset !== undefined)
            cornerOpenClicklessCornerVerticalOffset = Math.round(num(p.cornerOpenClicklessCornerVerticalOffset, 1, 0, 20))
        if (typeof p.cornerOpenVisualize === "boolean") cornerOpenVisualize = p.cornerOpenVisualize
        if (p.cornerOpenRegionWidth !== undefined) cornerOpenRegionWidth = Math.round(num(p.cornerOpenRegionWidth, 250, 1, 300))
        if (p.cornerOpenRegionHeight !== undefined) cornerOpenRegionHeight = Math.round(num(p.cornerOpenRegionHeight, 5, 1, 300))
        if (p.osdTimeout !== undefined) osdTimeout = Math.round(num(p.osdTimeout, 1000, 100, 3000))
        if (typeof p.overviewEnable === "boolean") overviewEnable = p.overviewEnable
        if (typeof p.overviewCenterIcons === "boolean") overviewCenterIcons = p.overviewCenterIcons
        if (p.overviewScale !== undefined)
            overviewScale = Math.round(num(p.overviewScale, 0.18, 0.01, 1.0) * 100) / 100
        if (p.overviewRows !== undefined) overviewRows = Math.round(num(p.overviewRows, 2, 1, 20))
        if (p.overviewColumns !== undefined) overviewColumns = Math.round(num(p.overviewColumns, 5, 1, 20))
        if (typeof p.overviewOrderRightLeft === "boolean") overviewOrderRightLeft = p.overviewOrderRightLeft
        if (typeof p.overviewOrderBottomUp === "boolean") overviewOrderBottomUp = p.overviewOrderBottomUp
        if (typeof p.wallpaperSelectorUseSystemFileDialog === "boolean")
            wallpaperSelectorUseSystemFileDialog = p.wallpaperSelectorUseSystemFileDialog
        if (typeof p.fontMainFamily === "string" && p.fontMainFamily.trim() !== "") fontMainFamily = p.fontMainFamily.trim()
        if (typeof p.fontNumbersFamily === "string" && p.fontNumbersFamily.trim() !== "") fontNumbersFamily = p.fontNumbersFamily.trim()
        if (typeof p.fontTitleFamily === "string" && p.fontTitleFamily.trim() !== "") fontTitleFamily = p.fontTitleFamily.trim()
        if (typeof p.fontMonospaceFamily === "string" && p.fontMonospaceFamily.trim() !== "") fontMonospaceFamily = p.fontMonospaceFamily.trim()
        if (typeof p.fontIconNerdFamily === "string" && p.fontIconNerdFamily.trim() !== "") fontIconNerdFamily = p.fontIconNerdFamily.trim()
        if (typeof p.fontReadingFamily === "string" && p.fontReadingFamily.trim() !== "") fontReadingFamily = p.fontReadingFamily.trim()
        if (typeof p.fontExpressiveFamily === "string" && p.fontExpressiveFamily.trim() !== "") fontExpressiveFamily = p.fontExpressiveFamily.trim()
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
        if (typeof p.barBorder === "boolean") barBorder = p.barBorder
        if (typeof p.barCompactIslands === "boolean")
            barCompactIslands = p.barCompactIslands
        if (typeof p.barBorderless === "boolean") barBorderless = p.barBorderless
        if (typeof p.barUnreadCount === "boolean") barUnreadCount = p.barUnreadCount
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
        if (typeof p.bgClockPlacementStrategy === "string")
            bgClockPlacementStrategy = normalizeChoice(p.bgClockPlacementStrategy, ["free", "leastBusy", "mostBusy"], "leastBusy")
        if (p.bgClockX !== undefined) bgClockX = num(p.bgClockX, 100, 0, 10000)
        if (p.bgClockY !== undefined) bgClockY = num(p.bgClockY, 100, 0, 10000)
        if (typeof p.bgClockStyle === "string")
            bgClockStyle = normalizeChoice(p.bgClockStyle, ["cookie", "digital"], "cookie")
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
        if (typeof p.networkingUserAgent === "string") networkingUserAgent = p.networkingUserAgent
        if (p.resourcesUpdateInterval !== undefined)
            resourcesUpdateInterval = Math.round(num(p.resourcesUpdateInterval, 3000, 100, 10000))
        if (typeof p.screenRecordSavePath === "string") screenRecordSavePath = p.screenRecordSavePath.trim()
        if (typeof p.searchSloppy === "boolean") searchSloppy = p.searchSloppy
        if (typeof p.searchPrefixAction === "string") searchPrefixAction = p.searchPrefixAction.slice(0, 16)
        if (typeof p.searchPrefixClipboard === "string") searchPrefixClipboard = p.searchPrefixClipboard.slice(0, 16)
        if (typeof p.searchPrefixEmojis === "string") searchPrefixEmojis = p.searchPrefixEmojis.slice(0, 16)
        if (typeof p.searchPrefixMath === "string") searchPrefixMath = p.searchPrefixMath.slice(0, 16)
        if (typeof p.searchPrefixShellCommand === "string") searchPrefixShellCommand = p.searchPrefixShellCommand.slice(0, 16)
        if (typeof p.searchPrefixWebSearch === "string") searchPrefixWebSearch = p.searchPrefixWebSearch.slice(0, 16)
        if (typeof p.searchEngineBaseUrl === "string") searchEngineBaseUrl = p.searchEngineBaseUrl.trim()
        if (p.aiChatPolicy !== undefined)
            aiChatPolicy = Math.round(num(p.aiChatPolicy, 1, 0, 2))
        if (typeof p.aiSystemPrompt === "string") aiSystemPrompt = p.aiSystemPrompt
        if (typeof p.aiTool === "string" && ["functions", "search", "none"].indexOf(p.aiTool) >= 0)
            aiTool = p.aiTool
        if (Array.isArray(p.aiExtraModels)) aiExtraModels = p.aiExtraModels
        if (typeof p.aiModel === "string" && p.aiModel.trim() !== "") aiModel = p.aiModel.trim()
        if (p.aiTemperature !== undefined)
            aiTemperature = Math.round(num(p.aiTemperature, 0.5, 0, 2) * 100) / 100
        if (Array.isArray(p.searchExcludedSites)) {
            var sites = []
            for (var si = 0; si < p.searchExcludedSites.length; si++) {
                var site = String(p.searchExcludedSites[si] || "").trim()
                if (site !== "" && sites.indexOf(site) < 0)
                    sites.push(site)
            }
            searchExcludedSites = sites
        }
        if (typeof p.wallpaperDir === "string" && p.wallpaperDir !== "") wallpaperDir = p.wallpaperDir
        if (typeof p.wallpaper === "string") wallpaper = p.wallpaper
        if (typeof p.ocrTargetLang === "string" && p.ocrTargetLang !== "") ocrTargetLang = p.ocrTargetLang
        if (typeof p.paletteScheme === "string") paletteScheme = normalizeScheme(p.paletteScheme)
        if (typeof p.paletteAccent === "string") {
            var accent = normalizeAccent(p.paletteAccent)
            if (accent !== null) paletteAccent = accent
        }
        if (typeof p.enableAppsAndShell === "boolean") enableAppsAndShell = p.enableAppsAndShell
        if (typeof p.enableTerminal === "boolean") enableTerminal = p.enableTerminal
        if (typeof p.terminalForceDark === "boolean") terminalForceDark = p.terminalForceDark
        if (p.terminalHarmony !== undefined)
            terminalHarmony = Math.round(num(p.terminalHarmony, 0.6, 0, 1) * 100) / 100
        if (p.terminalHarmonizeThreshold !== undefined)
            terminalHarmonizeThreshold = Math.round(num(p.terminalHarmonizeThreshold, 100, 0, 180))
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
        powerProfileAc = normalizeChoice(p.powerProfileAc, powerProfiles, powerProfileAc)
        powerProfileBattery = normalizeChoice(p.powerProfileBattery, powerProfiles, powerProfileBattery)
        if (typeof p.powerSaverOnLow === "boolean") powerSaverOnLow = p.powerSaverOnLow
        if (p.powerSaverThreshold !== undefined)
            powerSaverThreshold = Math.round(num(p.powerSaverThreshold, 20, 1, 100))
        if (p.idleScreenOffAc !== undefined) idleScreenOffAc = Math.round(num(p.idleScreenOffAc, idleScreenOffAc, 0, 86400))
        if (p.idleLockAc !== undefined) idleLockAc = Math.round(num(p.idleLockAc, idleLockAc, 0, 86400))
        if (p.idleSuspendAc !== undefined) idleSuspendAc = Math.round(num(p.idleSuspendAc, idleSuspendAc, 0, 86400))
        if (p.idleScreenOffBattery !== undefined) idleScreenOffBattery = Math.round(num(p.idleScreenOffBattery, idleScreenOffBattery, 0, 86400))
        if (p.idleLockBattery !== undefined) idleLockBattery = Math.round(num(p.idleLockBattery, idleLockBattery, 0, 86400))
        if (p.idleSuspendBattery !== undefined) idleSuspendBattery = Math.round(num(p.idleSuspendBattery, idleSuspendBattery, 0, 86400))
        lidCloseAction = normalizeChoice(p.lidCloseAction, lidCloseActions, lidCloseAction)
        powerButtonAction = normalizeChoice(p.powerButtonAction, powerButtonActions, powerButtonAction)
        if (p.pinnedApps && typeof p.pinnedApps.length === "number") {
            var pins = []
            for (var i = 0; i < p.pinnedApps.length; i++) {
                var pin = canonicalPin(p.pinnedApps[i])
                if (pin !== "" && pins.indexOf(pin) < 0)
                    pins.push(pin)
            }
            pinnedApps = pins
        }
        if (p.filesDefaultView === "grid" || p.filesDefaultView === "list")
            filesDefaultView = p.filesDefaultView
        if (typeof p.filesSingleClickOpen === "boolean") filesSingleClickOpen = p.filesSingleClickOpen
        if (["name", "modified", "created", "size", "type"].indexOf(p.filesSortKey) >= 0)
            filesSortKey = p.filesSortKey
        if (typeof p.filesSortReverse === "boolean") filesSortReverse = p.filesSortReverse
        if (typeof p.filesFoldersFirst === "boolean") filesFoldersFirst = p.filesFoldersFirst
        if (typeof p.filesShowHidden === "boolean") filesShowHidden = p.filesShowHidden
        if (["iso", "short", "relative"].indexOf(p.filesDateFormat) >= 0)
            filesDateFormat = p.filesDateFormat
        if (["default", "system"].indexOf(p.filesIconStyle) >= 0)
            filesIconStyle = p.filesIconStyle
        if (["floating", "tiling"].indexOf(p.filesWindowMode) >= 0)
            filesWindowMode = p.filesWindowMode
        if (typeof p.filesSidebarHome === "boolean") filesSidebarHome = p.filesSidebarHome
        if (typeof p.filesSidebarXdg === "boolean") filesSidebarXdg = p.filesSidebarXdg
        if (typeof p.filesSidebarBookmarks === "boolean") filesSidebarBookmarks = p.filesSidebarBookmarks
        if (typeof p.filesSidebarTrash === "boolean") filesSidebarTrash = p.filesSidebarTrash
        if (typeof p.filesSidebarDevices === "boolean") filesSidebarDevices = p.filesSidebarDevices
        if (typeof p.filesSidebarRecent === "boolean") filesSidebarRecent = p.filesSidebarRecent
        if (typeof p.filesSidebarStarred === "boolean") filesSidebarStarred = p.filesSidebarStarred
        if (typeof p.filesThumbnails === "boolean") filesThumbnails = p.filesThumbnails
        if (typeof p.filesPreviewPane === "boolean") filesPreviewPane = p.filesPreviewPane
        if (typeof p.filesConfirmTrash === "boolean") filesConfirmTrash = p.filesConfirmTrash
        if (typeof p.filesConfirmDelete === "boolean") filesConfirmDelete = p.filesConfirmDelete
        if (typeof p.filesConfirmEmptyTrash === "boolean") filesConfirmEmptyTrash = p.filesConfirmEmptyTrash
        if (typeof p.filesTerminalCommand === "string" && p.filesTerminalCommand.trim() !== "")
            filesTerminalCommand = p.filesTerminalCommand.trim()
        if (p.filesListColumns && typeof p.filesListColumns.length === "number")
            filesListColumns = normalizeFilesColumns(p.filesListColumns)
        if (p.filesGridCaptions && typeof p.filesGridCaptions.length === "number")
            filesGridCaptions = normalizeFilesGridCaptions(p.filesGridCaptions)
        loading = false
        return true
    }

    function payload() {
        return {
            paletteScheme: paletteScheme,
            paletteAccent: paletteAccent,
            enableAppsAndShell: enableAppsAndShell,
            enableTerminal: enableTerminal,
            terminalForceDark: terminalForceDark,
            terminalHarmony: terminalHarmony,
            terminalHarmonizeThreshold: terminalHarmonizeThreshold,
            terminalFgBoost: terminalFgBoost,
            transparency: transparency,
            transparencyAuto: transparencyAuto,
            transparencyAmount: transparencyAmount,
            blur: blur,
            blurSize: blurSize,
            blurWindows: blurWindows,
            settingsWindowMode: settingsWindowMode,
            reduceMotion: reduceMotion,
            highContrast: highContrast,
            fontScale: fontScale,
            fakeScreenRounding: fakeScreenRounding,
            sidebarKeepLoaded: sidebarKeepLoaded,
            cheatsheetSuperKey: cheatsheetSuperKey,
            cheatsheetUseMacSymbol: cheatsheetUseMacSymbol,
            cheatsheetUseFnSymbol: cheatsheetUseFnSymbol,
            cheatsheetUseMouseSymbol: cheatsheetUseMouseSymbol,
            cheatsheetSplitButtons: cheatsheetSplitButtons,
            cheatsheetKeyFontSize: cheatsheetKeyFontSize,
            cheatsheetCommentFontSize: cheatsheetCommentFontSize,
            dockEnable: dockEnable,
            dockHoverToReveal: dockHoverToReveal,
            dockPinnedOnStartup: dockPinnedOnStartup,
            dockMonochromeIcons: dockMonochromeIcons,
            launcherStyle: launcherStyle,
            launcherLayout: launcherLayout,
            launcherShowRecent: launcherShowRecent,
            launcherRecentCount: launcherRecentCount,
            launcherRankByUsage: launcherRankByUsage,
            launcherShowWindows: launcherShowWindows,
            launcherBlurBackground: launcherBlurBackground,
            launcherHiddenApps: launcherHiddenApps.slice(),
            lockUseHyprlock: lockUseHyprlock,
            lockLaunchOnStartup: lockLaunchOnStartup,
            lockRequirePasswordToPower: lockRequirePasswordToPower,
            lockUnlockKeyring: lockUnlockKeyring,
            lockMaterialShapeChars: lockMaterialShapeChars,
            lockDesign: lockDesign,
            lockLooks: lockLooks,
            lockShowDate: lockShowDate,
            lockShowUser: lockShowUser,
            lockShowLayout: lockShowLayout,
            lockShowBattery: lockShowBattery,
            lockShowPower: lockShowPower,
            lockBlurExtraZoom: lockBlurExtraZoom,
            notifTimeout: notifTimeout,
            notifForceMonitorEnable: notifForceMonitorEnable,
            notifForceMonitorName: notifForceMonitorName,
            overlayOpeningZoomAnimation: overlayOpeningZoomAnimation,
            overlayDarkenScreen: overlayDarkenScreen,
            overlayClickthroughOpacity: overlayClickthroughOpacity,
            crosshairCode: crosshairCode,
            overlayFloatingImageSource: overlayFloatingImageSource,
            overlayFloatingImageScale: overlayFloatingImageScale,
            regionTargetWindows: regionTargetWindows,
            regionTargetLayers: regionTargetLayers,
            regionTargetContent: regionTargetContent,
            regionTargetShowLabel: regionTargetShowLabel,
            regionTargetOpacity: regionTargetOpacity,
            regionContentRegionOpacity: regionContentRegionOpacity,
            regionSelectionPadding: regionSelectionPadding,
            regionShowAimLines: regionShowAimLines,
            regionCircleStrokeWidth: regionCircleStrokeWidth,
            regionCirclePadding: regionCirclePadding,
            regionUseSatty: regionUseSatty,
            regionSearchUseCircleSelection: regionSearchUseCircleSelection,
            screenSnipSavePath: screenSnipSavePath,
            sidebarTranslatorEnable: sidebarTranslatorEnable,
            translatorSourceLanguage: translatorSourceLanguage,
            translatorTargetLanguage: translatorTargetLanguage,
            sidebarQuickTogglesStyle: sidebarQuickTogglesStyle,
            sidebarQuickTogglesColumns: sidebarQuickTogglesColumns,
            sidebarQuickToggles: (sidebarQuickToggles || []).slice(),
            sidebarQuickSlidersEnable: sidebarQuickSlidersEnable,
            sidebarQuickSlidersShowBrightness: sidebarQuickSlidersShowBrightness,
            sidebarQuickSlidersShowVolume: sidebarQuickSlidersShowVolume,
            sidebarQuickSlidersShowMic: sidebarQuickSlidersShowMic,
            nightLightAutomatic: nightLightAutomatic,
            nightLightFrom: nightLightFrom,
            nightLightTo: nightLightTo,
            nightLightColorTemperature: nightLightColorTemperature,
            antiFlashbangBrightness: antiFlashbangBrightness,
            oskLayout: oskLayout,
            oskPinnedOnStartup: oskPinnedOnStartup,
            cornerOpenEnable: cornerOpenEnable,
            cornerOpenBottom: cornerOpenBottom,
            cornerOpenValueScroll: cornerOpenValueScroll,
            cornerOpenClickless: cornerOpenClickless,
            cornerOpenClicklessCornerEnd: cornerOpenClicklessCornerEnd,
            cornerOpenClicklessCornerVerticalOffset: cornerOpenClicklessCornerVerticalOffset,
            cornerOpenVisualize: cornerOpenVisualize,
            cornerOpenRegionWidth: cornerOpenRegionWidth,
            cornerOpenRegionHeight: cornerOpenRegionHeight,
            osdTimeout: osdTimeout,
            overviewEnable: overviewEnable,
            overviewCenterIcons: overviewCenterIcons,
            overviewScale: overviewScale,
            overviewRows: overviewRows,
            overviewColumns: overviewColumns,
            overviewOrderRightLeft: overviewOrderRightLeft,
            overviewOrderBottomUp: overviewOrderBottomUp,
            wallpaperSelectorUseSystemFileDialog: wallpaperSelectorUseSystemFileDialog,
            fontMainFamily: fontMainFamily,
            fontNumbersFamily: fontNumbersFamily,
            fontTitleFamily: fontTitleFamily,
            fontMonospaceFamily: fontMonospaceFamily,
            fontIconNerdFamily: fontIconNerdFamily,
            fontReadingFamily: fontReadingFamily,
            fontExpressiveFamily: fontExpressiveFamily,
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
            barBorder: barBorder,
            barCompactIslands: barCompactIslands,
            barUnreadCount: barUnreadCount,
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
            bgClockPlacementStrategy: bgClockPlacementStrategy,
            bgClockX: bgClockX,
            bgClockY: bgClockY,
            bgClockStyle: bgClockStyle,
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
            networkingUserAgent: networkingUserAgent,
            resourcesUpdateInterval: resourcesUpdateInterval,
            screenRecordSavePath: screenRecordSavePath,
            searchSloppy: searchSloppy,
            searchPrefixAction: searchPrefixAction,
            searchPrefixClipboard: searchPrefixClipboard,
            searchPrefixEmojis: searchPrefixEmojis,
            searchPrefixMath: searchPrefixMath,
            searchPrefixShellCommand: searchPrefixShellCommand,
            searchPrefixWebSearch: searchPrefixWebSearch,
            searchEngineBaseUrl: searchEngineBaseUrl,
            searchExcludedSites: (searchExcludedSites || []).slice(),
            aiChatPolicy: aiChatPolicy,
            aiSystemPrompt: aiSystemPrompt,
            aiTool: aiTool,
            aiExtraModels: (aiExtraModels || []).slice(),
            aiModel: aiModel,
            aiTemperature: aiTemperature,
            wallpaperDir: wallpaperDir,
            wallpaper: wallpaper,
            ocrTargetLang: ocrTargetLang,
            batteryLowThreshold: batteryLowThreshold,
            batteryCriticalThreshold: batteryCriticalThreshold,
            powerProfileAc: powerProfileAc,
            powerProfileBattery: powerProfileBattery,
            powerSaverOnLow: powerSaverOnLow,
            powerSaverThreshold: powerSaverThreshold,
            idleScreenOffAc: idleScreenOffAc,
            idleLockAc: idleLockAc,
            idleSuspendAc: idleSuspendAc,
            idleScreenOffBattery: idleScreenOffBattery,
            idleLockBattery: idleLockBattery,
            idleSuspendBattery: idleSuspendBattery,
            lidCloseAction: lidCloseAction,
            powerButtonAction: powerButtonAction,
            touchpadTapToClick: touchpadTapToClick,
            touchpadNaturalScroll: touchpadNaturalScroll,
            sensitivity: sensitivity,
            repeatRate: repeatRate,
            repeatDelay: repeatDelay,
            pinnedApps: (pinnedApps || []).slice(),
            filesDefaultView: filesDefaultView,
            filesSingleClickOpen: filesSingleClickOpen,
            filesSortKey: filesSortKey,
            filesSortReverse: filesSortReverse,
            filesFoldersFirst: filesFoldersFirst,
            filesShowHidden: filesShowHidden,
            filesDateFormat: filesDateFormat,
            filesIconStyle: filesIconStyle,
            filesWindowMode: filesWindowMode,
            filesSidebarHome: filesSidebarHome,
            filesSidebarXdg: filesSidebarXdg,
            filesSidebarBookmarks: filesSidebarBookmarks,
            filesSidebarTrash: filesSidebarTrash,
            filesSidebarDevices: filesSidebarDevices,
            filesSidebarRecent: filesSidebarRecent,
            filesSidebarStarred: filesSidebarStarred,
            filesThumbnails: filesThumbnails,
            filesPreviewPane: filesPreviewPane,
            filesConfirmTrash: filesConfirmTrash,
            filesConfirmDelete: filesConfirmDelete,
            filesConfirmEmptyTrash: filesConfirmEmptyTrash,
            filesTerminalCommand: filesTerminalCommand,
            filesListColumns: (filesListColumns || []).slice(),
            filesGridCaptions: (filesGridCaptions || []).slice()
        }
    }

    // settings.json.bak holds the last settings that loaded correctly. An
    // unreadable settings.json is kept as settings.json.corrupt and replaced
    // from the backup (D-307). A deleted file means "reset to defaults".
    function loadFile(text) {
        if (load(text)) {
            loaded = true
            if (String(backupFile.text() || "") !== text)
                backupFile.setText(text)
            return
        }
        if (loaded)
            return
        console.warn("settings.json is not valid JSON; restoring settings.json.bak")
        corruptFile.setText(text)
        load(backupFile.text())
        loaded = true
        save()
    }

    function save(apply) {
        if (loading || !loaded)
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

    // --- Files settings (FILES-56/57, D-282/D-283) -------------------------
    function normalizeFilesColumns(v) {
        var allowed = ["name", "size", "modified", "type", "owner", "group",
            "permissions", "mime", "location", "accessed", "created"]
        var out = []
        for (var i = 0; i < (v || []).length; i++) {
            var key = String(v[i] || "")
            if (allowed.indexOf(key) >= 0 && out.indexOf(key) < 0)
                out.push(key)
        }
        if (out.indexOf("name") < 0)
            out.unshift("name")
        return out
    }
    function normalizeFilesGridCaptions(v) {
        var allowed = ["name", "size", "modified"]
        var out = []
        for (var i = 0; i < (v || []).length; i++) {
            var key = String(v[i] || "")
            if (allowed.indexOf(key) >= 0 && out.indexOf(key) < 0)
                out.push(key)
        }
        if (out.indexOf("name") < 0)
            out.unshift("name")
        return out
    }
    function setFilesSetting(key, value) {
        switch (String(key || "")) {
        case "filesDefaultView":
            if (["grid", "list"].indexOf(String(value)) < 0 || filesDefaultView === value) return
            filesDefaultView = String(value)
            break
        case "filesSingleClickOpen": filesSingleClickOpen = !!value; break
        case "filesSortKey":
            if (["name", "modified", "created", "size", "type"].indexOf(String(value)) < 0 || filesSortKey === value) return
            filesSortKey = String(value)
            break
        case "filesSortReverse": filesSortReverse = !!value; break
        case "filesFoldersFirst": filesFoldersFirst = !!value; break
        case "filesShowHidden": filesShowHidden = !!value; break
        case "filesIconStyle":
            if (["default", "system"].indexOf(String(value)) < 0 || filesIconStyle === value) return
            filesIconStyle = String(value)
            break
        case "filesWindowMode":
            if (["floating", "tiling"].indexOf(String(value)) < 0 || filesWindowMode === value) return
            filesWindowMode = String(value)
            break
        case "filesDateFormat":
            if (["iso", "short", "relative"].indexOf(String(value)) < 0 || filesDateFormat === value) return
            filesDateFormat = String(value)
            break
        case "filesSidebarHome": filesSidebarHome = !!value; break
        case "filesSidebarXdg": filesSidebarXdg = !!value; break
        case "filesSidebarBookmarks": filesSidebarBookmarks = !!value; break
        case "filesSidebarTrash": filesSidebarTrash = !!value; break
        case "filesSidebarDevices": filesSidebarDevices = !!value; break
        case "filesSidebarRecent": filesSidebarRecent = !!value; break
        case "filesSidebarStarred": filesSidebarStarred = !!value; break
        case "filesThumbnails": filesThumbnails = !!value; break
        case "filesPreviewPane": filesPreviewPane = !!value; break
        case "filesConfirmTrash": filesConfirmTrash = !!value; break
        case "filesConfirmDelete": filesConfirmDelete = !!value; break
        case "filesConfirmEmptyTrash": filesConfirmEmptyTrash = !!value; break
        case "filesTerminalCommand":
            var cmd = String(value === undefined || value === null ? "" : value).trim()
            if (cmd === "" || filesTerminalCommand === cmd) return
            filesTerminalCommand = cmd
            break
        case "filesListColumns":
            filesListColumns = normalizeFilesColumns(value)
            break
        case "filesGridCaptions":
            filesGridCaptions = normalizeFilesGridCaptions(value)
            break
        default: return false
        }
        save(false)
        return true
    }

    // --- Setters (settings UI) ----------------------------------------------
    function setTransparency(v) { transparency = !!v; save() }
    function normalizeTransparencyAmount(v) {
        return Math.round(num(v, Tokens.defaultBackgroundTransparency, 0,
            Tokens.maxBackgroundTransparency) * 100) / 100
    }
    function setTransparencyAuto(v) { transparencyAuto = !!v; save(false) }
    function setTransparencyAmount(v) {
        var n = normalizeTransparencyAmount(v)
        if (transparencyAmount === n) return
        transparencyAmount = n
        save(false)
    }
    function setBlur(v) { blur = !!v; save() }
    function setBlurSize(v) {
        var n = Math.round(num(v, 10, 1, 20))
        if (blurSize === n) return
        blurSize = n
        save()
    }
    function setBlurWindows(v) { blurWindows = !!v; save() }
    function setSettingsWindowMode(v) {
        var s = String(v)
        if (["floating", "tiling"].indexOf(s) < 0 || settingsWindowMode === s) return
        settingsWindowMode = s
        save()
    }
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

    // --- Interface page options (SETTINGS-2, D-205) --------------------------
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

    // --- Power page (D-342) --------------------------------------------------

    // key: powerProfileAc or powerProfileBattery
    function setPowerProfileFor(key, v) {
        var s = normalizeChoice(v, powerProfiles, root[key])
        if (root[key] === s)
            return
        root[key] = s
        save(false)
    }
    function setPowerSaverOnLow(v) {
        var on = !!v
        if (powerSaverOnLow === on)
            return
        powerSaverOnLow = on
        save(false)
    }
    function setPowerSaverThreshold(v) {
        var n = Math.round(num(v, 20, 1, 100))
        if (powerSaverThreshold === n)
            return
        powerSaverThreshold = n
        save(false)
    }
    // key: one of idleTimeoutKeys
    function setIdleTimeout(key, v) {
        var n = Math.round(num(v, root[key], 0, 86400))
        if (root[key] === n)
            return
        root[key] = n
        save(false)
    }
    function setLidCloseAction(v) {
        var s = normalizeChoice(v, lidCloseActions, lidCloseAction)
        if (lidCloseAction === s)
            return
        lidCloseAction = s
        save(false)
    }
    function setPowerButtonAction(v) {
        var s = normalizeChoice(v, powerButtonActions, powerButtonAction)
        if (powerButtonAction === s)
            return
        powerButtonAction = s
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
    function setBarBorder(v) {
        var on = !!v
        if (barBorder === on)
            return
        barBorder = on
        save(false)
    }
    function setBarCompactIslands(v) {
        var on = !!v
        if (barCompactIslands === on)
            return
        barCompactIslands = on
        save(false)
    }
    function setBarUnreadCount(v) {
        var on = !!v
        if (barUnreadCount === on)
            return
        barUnreadCount = on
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

    function setEnableAppsAndShell(v) {
        var on = !!v
        if (enableAppsAndShell === on)
            return
        enableAppsAndShell = on
        save(false)
        regeneratePalette()
    }

    function setEnableTerminal(v) {
        var on = !!v
        if (enableTerminal === on)
            return
        enableTerminal = on
        save(false)
        regeneratePalette()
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

    function setTerminalHarmonizeThreshold(v) {
        var n = Math.round(num(v, 100, 0, 180))
        if (terminalHarmonizeThreshold === n)
            return
        terminalHarmonizeThreshold = n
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

    // Fonts (D-205): Tokens.js reads the families from settings.json at shell
    // start; reload the shell process (debounced) after a font edit so the new
    // families apply live. The settings window is a separate process.
    property bool fontReloadPending: false
    Timer {
        id: fontReloadTimer
        interval: 700
        repeat: false
        onTriggered: root.reloadShell()
    }
    Process {
        id: fontReloadProc
        onExited: {
            if (root.fontReloadPending) {
                root.fontReloadPending = false
                root.reloadShell()
            }
        }
    }
    function reloadShell() {
        if (fontReloadProc.running) {
            fontReloadPending = true
            return
        }
        fontReloadProc.command = ["qs", "-c", "shell", "ipc", "call", "shell", "reload"]
        fontReloadProc.running = true
    }
    function scheduleFontReload() {
        fontReloadTimer.restart()
    }

    function setBatteryLowThreshold(v) { batteryLowThreshold = Math.round(num(v, 15, 1, 100)); save(false) }
    function setBatteryCriticalThreshold(v) { batteryCriticalThreshold = Math.round(num(v, 7, 1, 100)); save(false) }
    function normalizeQuickToggles(list) {
        var allowed = ["network", "bluetooth", "idleInhibitor",
            "nightLight", "dnd", "history", "darkMode",
            "gameMode", "audio", "wallpaper", "mic", "screenSnip",
            "colorPicker", "onScreenKeyboard", "record", "profile",
            "antiFlashbang"]
        var out = []
        var src = list || []
        for (var i = 0; i < src.length; i++) {
            var t = src[i] || {}
            var type = String(t.type || "")
            if (allowed.indexOf(type) < 0)
                continue
            out.push({ "size": Math.max(1, Math.min(2, Math.round(Number(t.size) || 1))), "type": type })
        }
        // An empty array is a valid edit-mode state (every toggle disabled —
        // dots AndroidQuickPanel then lists them all under the unused
        // section); only fall back to the default when the input had entries
        // but none survived the allowlist filter.
        if (out.length > 0 || src.length === 0)
            return out
        return [
            { "size": 2, "type": "network" },
            { "size": 2, "type": "bluetooth" },
            { "size": 1, "type": "dnd" },
            { "size": 1, "type": "mic" },
            { "size": 2, "type": "audio" },
            { "size": 1, "type": "darkMode" },
            { "size": 1, "type": "wallpaper" }
        ]
    }
    function setCheatsheetSuperKey(v) {
        var s = String(v === undefined || v === null ? "" : v)
        if (s === "" || cheatsheetSuperKey === s) return
        cheatsheetSuperKey = s
        save(false)
    }
    function setCheatsheetUseMacSymbol(v) { var on = !!v; if (cheatsheetUseMacSymbol === on) return; cheatsheetUseMacSymbol = on; save(false) }
    function setCheatsheetUseFnSymbol(v) { var on = !!v; if (cheatsheetUseFnSymbol === on) return; cheatsheetUseFnSymbol = on; save(false) }
    function setCheatsheetUseMouseSymbol(v) { var on = !!v; if (cheatsheetUseMouseSymbol === on) return; cheatsheetUseMouseSymbol = on; save(false) }
    function setCheatsheetSplitButtons(v) { var on = !!v; if (cheatsheetSplitButtons === on) return; cheatsheetSplitButtons = on; save(false) }
    function setCheatsheetKeyFontSize(v) { var n = Math.round(num(v, 13, 8, 30)); if (cheatsheetKeyFontSize === n) return; cheatsheetKeyFontSize = n; save(false) }
    function setCheatsheetCommentFontSize(v) { var n = Math.round(num(v, 13, 8, 30)); if (cheatsheetCommentFontSize === n) return; cheatsheetCommentFontSize = n; save(false) }
    function setDockEnable(v) { var on = !!v; if (dockEnable === on) return; dockEnable = on; save(false) }
    function setDockHoverToReveal(v) { var on = !!v; if (dockHoverToReveal === on) return; dockHoverToReveal = on; save(false) }
    function setDockPinnedOnStartup(v) { var on = !!v; if (dockPinnedOnStartup === on) return; dockPinnedOnStartup = on; save(false) }
    function setDockMonochromeIcons(v) { var on = !!v; if (dockMonochromeIcons === on) return; dockMonochromeIcons = on; save(false) }
    function setLauncherStyle(v) { launcherStyle = normalizeChoice(v, ["shelf", "stage"], launcherStyle); save(false) }
    function setLauncherLayout(v) { launcherLayout = normalizeChoice(v, ["list", "grid"], launcherLayout); save(false) }
    function setLauncherShowRecent(v) { launcherShowRecent = !!v; save(false) }
    function setLauncherRecentCount(v) { launcherRecentCount = Math.round(num(v, 6, 4, 8)); save(false) }
    function setLauncherRankByUsage(v) { launcherRankByUsage = !!v; save(false) }
    function setLauncherShowWindows(v) { launcherShowWindows = !!v; save(false) }
    function setLauncherBlurBackground(v) { launcherBlurBackground = !!v; save(false) }
    function setLauncherAppHidden(id, hidden) {
        var next = launcherHiddenApps.filter(other => other !== id)
        launcherHiddenApps = hidden ? next.concat([String(id)]) : next
        save(false)
    }
    function setLockUseHyprlock(v) { var on = !!v; if (lockUseHyprlock === on) return; lockUseHyprlock = on; save(false) }
    function setLockLaunchOnStartup(v) { var on = !!v; if (lockLaunchOnStartup === on) return; lockLaunchOnStartup = on; save(false) }
    function setLockRequirePasswordToPower(v) { var on = !!v; if (lockRequirePasswordToPower === on) return; lockRequirePasswordToPower = on; save(false) }
    function setLockUnlockKeyring(v) { var on = !!v; if (lockUnlockKeyring === on) return; lockUnlockKeyring = on; save(false) }
    function setLockMaterialShapeChars(v) { var on = !!v; if (lockMaterialShapeChars === on) return; lockMaterialShapeChars = on; save(false) }
    function lockLookFor(design) {
        return Object.assign({}, lockLookDefaults[design] || lockLookDefaults.horizon,
            lockLooks[design] || {})
    }
    function normalizeLockValue(key, value, fallback) {
        switch (key) {
        case "source": return normalizeChoice(value, lockSources, fallback)
        case "image": return String(value === undefined || value === null ? "" : value).trim()
        case "blur": return typeof value === "boolean" ? value : fallback
        default: return Math.round(num(value, fallback, 0, 90))
        }
    }
    function normalizeLockLooks(value) {
        var out = {}
        for (var design in lockLookDefaults) {
            var saved = value[design]
            if (!saved || typeof saved !== "object")
                continue
            out[design] = {}
            for (var key in lockLookDefaults[design]) {
                if (saved[key] !== undefined)
                    out[design][key] = normalizeLockValue(key, saved[key],
                        lockLookDefaults[design][key])
            }
        }
        return out
    }
    function setLockDesign(v) {
        var s = normalizeChoice(v, lockDesigns, lockDesign)
        if (lockDesign === s) return
        lockDesign = s
        save(false)
    }
    // Changes one background value of the current design.
    function setLockLook(key, value) {
        var n = normalizeLockValue(key, value, lockLook[key])
        if (lockLook[key] === n) return
        var look = Object.assign({}, lockLooks[lockDesign] || {})
        look[key] = n
        var looks = Object.assign({}, lockLooks)
        looks[lockDesign] = look
        lockLooks = looks
        save(false)
    }
    function setLockShowDate(v) { var on = !!v; if (lockShowDate === on) return; lockShowDate = on; save(false) }
    function setLockShowUser(v) { var on = !!v; if (lockShowUser === on) return; lockShowUser = on; save(false) }
    function setLockShowLayout(v) { var on = !!v; if (lockShowLayout === on) return; lockShowLayout = on; save(false) }
    function setLockShowBattery(v) { var on = !!v; if (lockShowBattery === on) return; lockShowBattery = on; save(false) }
    function setLockShowPower(v) { var on = !!v; if (lockShowPower === on) return; lockShowPower = on; save(false) }
    function setLockBlurExtraZoom(v) {
        var n = Math.round(num(v, 1.1, 0.01, 1.5) * 100) / 100
        if (lockBlurExtraZoom === n) return
        lockBlurExtraZoom = n
        save(false)
    }
    function setNotifTimeout(v) { var n = Math.round(num(v, 7000, 1000, 60000)); if (notifTimeout === n) return; notifTimeout = n; save(false) }
    function setNotifForceMonitorEnable(v) { var on = !!v; if (notifForceMonitorEnable === on) return; notifForceMonitorEnable = on; save(false) }
    function setNotifForceMonitorName(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (notifForceMonitorName === s) return; notifForceMonitorName = s; save(false) }
    function setOverlayOpeningZoomAnimation(v) { var on = !!v; if (overlayOpeningZoomAnimation === on) return; overlayOpeningZoomAnimation = on; save(false) }
    function setOverlayDarkenScreen(v) { var on = !!v; if (overlayDarkenScreen === on) return; overlayDarkenScreen = on; save(false) }
    function setOverlayClickthroughOpacity(v) {
        var n = Math.round(num(v, 0.8, 0, 1) * 100) / 100
        if (overlayClickthroughOpacity === n) return
        overlayClickthroughOpacity = n
        save(false)
    }
    function setCrosshairCode(v) { var s = String(v === undefined || v === null ? "" : v); if (crosshairCode === s) return; crosshairCode = s; save(false) }
    function setOverlayFloatingImageSource(v) { var s = String(v === undefined || v === null ? "" : v); if (overlayFloatingImageSource === s) return; overlayFloatingImageSource = s; save(false) }
    function setOverlayFloatingImageScale(v) {
        var n = Math.round(num(v, 0.5, 0.1, 5.0) * 100) / 100
        if (overlayFloatingImageScale === n) return
        overlayFloatingImageScale = n
        save(false)
    }
    function setRegionTargetWindows(v) { var on = !!v; if (regionTargetWindows === on) return; regionTargetWindows = on; save(false) }
    function setRegionTargetLayers(v) { var on = !!v; if (regionTargetLayers === on) return; regionTargetLayers = on; save(false) }
    function setRegionTargetContent(v) { var on = !!v; if (regionTargetContent === on) return; regionTargetContent = on; save(false) }
    function setRegionTargetShowLabel(v) { var on = !!v; if (regionTargetShowLabel === on) return; regionTargetShowLabel = on; save(false) }
    function setRegionTargetOpacity(v) {
        var n = Math.round(num(v, 0.3, 0, 1) * 100) / 100
        if (regionTargetOpacity === n) return
        regionTargetOpacity = n
        save(false)
    }
    function setRegionContentRegionOpacity(v) {
        var n = Math.round(num(v, 0.8, 0, 1) * 100) / 100
        if (regionContentRegionOpacity === n) return
        regionContentRegionOpacity = n
        save(false)
    }
    function setRegionSelectionPadding(v) { var n = Math.round(num(v, 5, 0, 100)); if (regionSelectionPadding === n) return; regionSelectionPadding = n; save(false) }
    function setRegionShowAimLines(v) { var on = !!v; if (regionShowAimLines === on) return; regionShowAimLines = on; save(false) }
    function setRegionCircleStrokeWidth(v) { var n = Math.round(num(v, 6, 1, 20)); if (regionCircleStrokeWidth === n) return; regionCircleStrokeWidth = n; save(false) }
    function setRegionCirclePadding(v) { var n = Math.round(num(v, 10, 0, 100)); if (regionCirclePadding === n) return; regionCirclePadding = n; save(false) }
    function setRegionUseSatty(v) { var on = !!v; if (regionUseSatty === on) return; regionUseSatty = on; save(false) }
    function setRegionSearchUseCircleSelection(v) { var on = !!v; if (regionSearchUseCircleSelection === on) return; regionSearchUseCircleSelection = on; save(false) }
    function setScreenSnipSavePath(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (screenSnipSavePath === s) return; screenSnipSavePath = s; save(false) }
    function setSidebarTranslatorEnable(v) { var on = !!v; if (sidebarTranslatorEnable === on) return; sidebarTranslatorEnable = on; save(false) }
    function setTranslatorSourceLanguage(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (s === "") s = "auto"; if (translatorSourceLanguage === s) return; translatorSourceLanguage = s; save(false) }
    function setTranslatorTargetLanguage(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (s === "") s = "auto"; if (translatorTargetLanguage === s) return; translatorTargetLanguage = s; save(false) }
    function setSidebarQuickTogglesStyle(v) {
        var s = normalizeChoice(v, ["classic", "android"], "android")
        if (sidebarQuickTogglesStyle === s) return
        sidebarQuickTogglesStyle = s
        save(false)
    }
    function setSidebarQuickTogglesColumns(v) { var n = Math.round(num(v, 4, 1, 8)); if (sidebarQuickTogglesColumns === n) return; sidebarQuickTogglesColumns = n; save(false) }
    function setSidebarQuickToggles(list) { sidebarQuickToggles = normalizeQuickToggles(list); save(false) }
    function setSidebarQuickSlidersEnable(v) { var on = !!v; if (sidebarQuickSlidersEnable === on) return; sidebarQuickSlidersEnable = on; save(false) }
    function setSidebarQuickSlidersShowBrightness(v) { var on = !!v; if (sidebarQuickSlidersShowBrightness === on) return; sidebarQuickSlidersShowBrightness = on; save(false) }
    function setSidebarQuickSlidersShowVolume(v) { var on = !!v; if (sidebarQuickSlidersShowVolume === on) return; sidebarQuickSlidersShowVolume = on; save(false) }
    function setSidebarQuickSlidersShowMic(v) { var on = !!v; if (sidebarQuickSlidersShowMic === on) return; sidebarQuickSlidersShowMic = on; save(false) }
    function setNightLightAutomatic(v) { var on = !!v; if (nightLightAutomatic === on) return; nightLightAutomatic = on; save(false) }
    function setNightLightFrom(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (!/^[0-9]{1,2}:[0-9]{2}$/.test(s) || nightLightFrom === s) return; nightLightFrom = s; save(false) }
    function setNightLightTo(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (!/^[0-9]{1,2}:[0-9]{2}$/.test(s) || nightLightTo === s) return; nightLightTo = s; save(false) }
    function setNightLightColorTemperature(v) { var n = Math.round(num(v, 5000, 1200, 6500)); if (nightLightColorTemperature === n) return; nightLightColorTemperature = n; save(false) }
    function setAntiFlashbangBrightness(v) { var on = !!v; if (antiFlashbangBrightness === on) return; antiFlashbangBrightness = on; save(false) }
    function setOskLayout(v) { var s = String(v === undefined || v === null ? "" : v).trim(); if (s === "" || oskLayout === s) return; oskLayout = s; save(false) }
    function setOskPinnedOnStartup(v) { var on = !!v; if (oskPinnedOnStartup === on) return; oskPinnedOnStartup = on; save(false) }
    function setCornerOpenEnable(v) { var on = !!v; if (cornerOpenEnable === on) return; cornerOpenEnable = on; save(false) }
    function setCornerOpenBottom(v) { var on = !!v; if (cornerOpenBottom === on) return; cornerOpenBottom = on; save(false) }
    function setCornerOpenValueScroll(v) { var on = !!v; if (cornerOpenValueScroll === on) return; cornerOpenValueScroll = on; save(false) }
    function setCornerOpenClickless(v) { var on = !!v; if (cornerOpenClickless === on) return; cornerOpenClickless = on; save(false) }
    function setCornerOpenClicklessCornerEnd(v) { var on = !!v; if (cornerOpenClicklessCornerEnd === on) return; cornerOpenClicklessCornerEnd = on; save(false) }
    function setCornerOpenClicklessCornerVerticalOffset(v) { var n = Math.round(num(v, 1, 0, 20)); if (cornerOpenClicklessCornerVerticalOffset === n) return; cornerOpenClicklessCornerVerticalOffset = n; save(false) }
    function setCornerOpenVisualize(v) { var on = !!v; if (cornerOpenVisualize === on) return; cornerOpenVisualize = on; save(false) }
    function setCornerOpenRegionWidth(v) { var n = Math.round(num(v, 250, 1, 300)); if (cornerOpenRegionWidth === n) return; cornerOpenRegionWidth = n; save(false) }
    function setCornerOpenRegionHeight(v) { var n = Math.round(num(v, 5, 1, 300)); if (cornerOpenRegionHeight === n) return; cornerOpenRegionHeight = n; save(false) }
    function setOsdTimeout(v) { var n = Math.round(num(v, 1000, 100, 3000)); if (osdTimeout === n) return; osdTimeout = n; save(false) }
    function setOverviewEnable(v) { var on = !!v; if (overviewEnable === on) return; overviewEnable = on; save(false) }
    function setOverviewCenterIcons(v) { var on = !!v; if (overviewCenterIcons === on) return; overviewCenterIcons = on; save(false) }
    function setOverviewScale(v) {
        var n = Math.round(num(v, 0.18, 0.01, 1.0) * 100) / 100
        if (overviewScale === n) return
        overviewScale = n
        save(false)
    }
    function setOverviewRows(v) { var n = Math.round(num(v, 2, 1, 20)); if (overviewRows === n) return; overviewRows = n; save(false) }
    function setOverviewColumns(v) { var n = Math.round(num(v, 5, 1, 20)); if (overviewColumns === n) return; overviewColumns = n; save(false) }
    function setOverviewOrderRightLeft(v) { var on = !!v; if (overviewOrderRightLeft === on) return; overviewOrderRightLeft = on; save(false) }
    function setOverviewOrderBottomUp(v) { var on = !!v; if (overviewOrderBottomUp === on) return; overviewOrderBottomUp = on; save(false) }
    function setWallpaperSelectorUseSystemFileDialog(v) { var on = !!v; if (wallpaperSelectorUseSystemFileDialog === on) return; wallpaperSelectorUseSystemFileDialog = on; save(false) }
    function setFontFamily(which, v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (s === "") return
        var changed = false
        if (which === "main" && fontMainFamily !== s) { fontMainFamily = s; changed = true }
        else if (which === "numbers" && fontNumbersFamily !== s) { fontNumbersFamily = s; changed = true }
        else if (which === "title" && fontTitleFamily !== s) { fontTitleFamily = s; changed = true }
        else if (which === "monospace" && fontMonospaceFamily !== s) { fontMonospaceFamily = s; changed = true }
        else if (which === "iconNerd" && fontIconNerdFamily !== s) { fontIconNerdFamily = s; changed = true }
        else if (which === "reading" && fontReadingFamily !== s) { fontReadingFamily = s; changed = true }
        else if (which === "expressive" && fontExpressiveFamily !== s) { fontExpressiveFamily = s; changed = true }
        if (changed) {
            save(false)
            scheduleFontReload()
        }
    }
    function setFontMainFamily(v) { setFontFamily("main", v) }
    function setFontNumbersFamily(v) { setFontFamily("numbers", v) }
    function setFontTitleFamily(v) { setFontFamily("title", v) }
    function setFontMonospaceFamily(v) { setFontFamily("monospace", v) }
    function setFontIconNerdFamily(v) { setFontFamily("iconNerd", v) }
    function setFontReadingFamily(v) { setFontFamily("reading", v) }
    function setFontExpressiveFamily(v) { setFontFamily("expressive", v) }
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
    // Services page setters (SETTINGS-2, D-212).
    function setNetworkingUserAgent(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (networkingUserAgent === s) return
        networkingUserAgent = s
        save(false)
    }
    function setResourcesUpdateInterval(v) {
        var n = Math.round(num(v, 3000, 100, 10000))
        if (resourcesUpdateInterval === n) return
        resourcesUpdateInterval = n
        save(false)
    }
    function setScreenRecordSavePath(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (screenRecordSavePath === s) return
        screenRecordSavePath = s
        save(false)
    }
    function setSearchSloppy(v) {
        var on = !!v
        if (searchSloppy === on) return
        searchSloppy = on
        save(false)
    }
    function setSearchPrefix(which, v) {
        var s = String(v === undefined || v === null ? "" : v).slice(0, 16)
        switch (String(which || "")) {
        case "action":
            if (searchPrefixAction === s) return
            searchPrefixAction = s
            break
        case "clipboard":
            if (searchPrefixClipboard === s) return
            searchPrefixClipboard = s
            break
        case "emojis":
            if (searchPrefixEmojis === s) return
            searchPrefixEmojis = s
            break
        case "math":
            if (searchPrefixMath === s) return
            searchPrefixMath = s
            break
        case "shellCommand":
            if (searchPrefixShellCommand === s) return
            searchPrefixShellCommand = s
            break
        case "webSearch":
            if (searchPrefixWebSearch === s) return
            searchPrefixWebSearch = s
            break
        default:
            return
        }
        save(false)
    }
    function setSearchEngineBaseUrl(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (searchEngineBaseUrl === s) return
        searchEngineBaseUrl = s
        save(false)
    }

    // AI chat (SETTINGS-2, D-215 — dots ai.* / policies.ai).
    function setAiChatPolicy(v) {
        var n = Math.round(num(v, 1, 0, 2))
        if (aiChatPolicy === n) return
        aiChatPolicy = n
        save(false)
    }
    function setAiSystemPrompt(v) {
        var s = String(v === undefined || v === null ? "" : v)
        if (aiSystemPrompt === s) return
        aiSystemPrompt = s
        save(false)
    }
    function setAiTool(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (["functions", "search", "none"].indexOf(s) < 0) return
        if (aiTool === s) return
        aiTool = s
        save(false)
    }
    function setAiTemperature(v) {
        var n = Math.round(num(v, 0.5, 0, 2) * 100) / 100
        if (aiTemperature === n) return
        aiTemperature = n
        save(false)
    }
    function setAiModel(v) {
        var s = String(v === undefined || v === null ? "" : v).trim()
        if (s === "" || aiModel === s) return
        aiModel = s
        save(false)
    }
    // Generic setter used by the AI `set_shell_config` function tool
    // (dots Config.setNestedValue). Accepts flat settings.json keys returned by
    // get_shell_config and coerces the string value to the property's type.
    function setField(key, value) {
        var k = String(key === undefined || key === null ? "" : key).trim()
        var raw = String(value === undefined || value === null ? "" : value).trim()
        var b = raw === "true" ? true : (raw === "false" ? false : !!value)
        var n = Number(raw)
        switch (k) {
        case "transparency": setTransparency(b); return true
        case "transparencyAuto": setTransparencyAuto(b); return true
        case "transparencyAmount": if (isFinite(n)) setTransparencyAmount(n); return true
        case "blur": setBlur(b); return true
        case "blurSize": if (isFinite(n)) setBlurSize(n); return true
        case "blurWindows": setBlurWindows(b); return true
        case "settingsWindowMode": setSettingsWindowMode(raw); return true
        case "reduceMotion": setReduceMotion(b); return true
        case "highContrast": setHighContrast(b); return true
        case "fontScale": if (isFinite(n)) setFontScale(n); return true
        case "cursorSize": if (isFinite(n)) setCursorSize(n); return true
        case "fakeScreenRounding": if (isFinite(n)) setFakeScreenRounding(n); return true
        case "barBorder": setBarBorder(b); return true
        case "barCompactIslands": setBarCompactIslands(b); return true
        case "barBorderless": setBarBorderless(b); return true
        case "barUnreadCount": setBarUnreadCount(b); return true
        case "barAutoHide": setBarAutoHide(b); return true
        case "trayMonochromeIcons": setTrayMonochromeIcons(b); return true
        case "sidebarKeepLoaded": setSidebarKeepLoaded(b); return true
        case "sidebarTranslatorEnable": setSidebarTranslatorEnable(b); return true
        case "dockEnable": setDockEnable(b); return true
        case "dockHoverToReveal": setDockHoverToReveal(b); return true
        case "dockPinnedOnStartup": setDockPinnedOnStartup(b); return true
        case "dockMonochromeIcons": setDockMonochromeIcons(b); return true
        case "launcherStyle": setLauncherStyle(raw.replace(/^"|"$/g, "")); return true
        case "launcherLayout": setLauncherLayout(raw.replace(/^"|"$/g, "")); return true
        case "launcherShowRecent": setLauncherShowRecent(b); return true
        case "launcherRecentCount": if (isFinite(n)) setLauncherRecentCount(n); return true
        case "launcherRankByUsage": setLauncherRankByUsage(b); return true
        case "launcherShowWindows": setLauncherShowWindows(b); return true
        case "launcherBlurBackground": setLauncherBlurBackground(b); return true
        case "lockUseHyprlock": setLockUseHyprlock(b); return true
        case "lockRequirePasswordToPower": setLockRequirePasswordToPower(b); return true
        case "lockDesign": setLockDesign(raw.replace(/^"|"$/g, "")); return true
        case "notifTimeout": if (isFinite(n)) setNotifTimeout(n); return true
        case "osdTimeout": if (isFinite(n)) setOsdTimeout(n); return true
        case "overviewEnable": setOverviewEnable(b); return true
        case "cornerOpenEnable": setCornerOpenEnable(b); return true
        case "cornerOpenClickless": setCornerOpenClickless(b); return true
        case "cornerOpenValueScroll": setCornerOpenValueScroll(b); return true
        case "audioProtection": setAudioProtection(b); return true
        case "audioProtectionMaxIncrease": if (isFinite(n)) setAudioProtectionMaxIncrease(n); return true
        case "audioProtectionMaxAllowed": if (isFinite(n)) setAudioProtectionMaxAllowed(n); return true
        case "batteryAutomaticSuspend": setBatteryAutomaticSuspend(b); return true
        case "batterySounds": setBatterySounds(b); return true
        case "secondPrecision": setSecondPrecision(b); return true
        case "timeFormat": setTimeFormat(raw.replace(/^"|"$/g, "")); return true
        case "uiLanguage": setUiLanguage(raw.replace(/^"|"$/g, "")); return true
        case "topLeftIcon": setTopLeftIcon(raw.replace(/^"|"$/g, "")); return true
        case "searchSloppy": setSearchSloppy(b); return true
        case "searchEngineBaseUrl": setSearchEngineBaseUrl(raw.replace(/^"|"$/g, "")); return true
        case "networkingUserAgent": setNetworkingUserAgent(raw.replace(/^"|"$/g, "")); return true
        case "fontMainFamily": setFontFamily("main", raw.replace(/^"|"$/g, "")); return true
        case "fontNumbersFamily": setFontFamily("numbers", raw.replace(/^"|"$/g, "")); return true
        case "fontTitleFamily": setFontFamily("title", raw.replace(/^"|"$/g, "")); return true
        case "fontMonospaceFamily": setFontFamily("monospace", raw.replace(/^"|"$/g, "")); return true
        case "fontReadingFamily": setFontFamily("reading", raw.replace(/^"|"$/g, "")); return true
        case "fontExpressiveFamily": setFontFamily("expressive", raw.replace(/^"|"$/g, "")); return true
        case "aiChatPolicy": if (isFinite(n)) setAiChatPolicy(n); return true
        case "aiSystemPrompt": setAiSystemPrompt(raw.replace(/^"|"$/g, "")); return true
        case "aiTool": setAiTool(raw.replace(/^"|"$/g, "")); return true
        case "aiTemperature": if (isFinite(n)) setAiTemperature(n); return true
        case "aiModel": setAiModel(raw.replace(/^"|"$/g, "")); return true
        default: return false
        }
    }

    // Wallpaper selection (THEME-1/2): the theme-apply script regenerates the
    // palette and writes the wallpaper path back into settings.json
    // (the FileView watcher fires); the shell's Background layer renders it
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
        // Atomic, so a crash or a concurrent reader never sees half a file;
        // FileView watchers follow the replaced file (D-306).
        atomicWrites: true
        onLoaded: root.loadFile(settingsFile.text())
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                root.loaded = true
        }
        // Reload and let onLoaded apply the fresh contents: reading text()
        // straight after reload() returns the previous value (queued write
        // finished without emitting loaded) and undoes a just-made selection
        // (same trap as Theme.qml themeFile, D-184; fixed in D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: backupFile
        path: root.settingsPath + ".bak"
        blockLoading: true
        printErrors: false
        atomicWrites: true
    }

    FileView {
        id: corruptFile
        path: root.settingsPath + ".corrupt"
        preload: false
        printErrors: false
        atomicWrites: true
    }
}
