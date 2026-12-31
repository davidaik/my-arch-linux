//@ pragma UseQApplication
//
// Standalone settings window (SETTINGS-1…5, DESIGN-14, DESIGN-17, D-78, D-81,
// Phase 7, D-134; dots-hyprland `settings.qml` structure and styling —
// Phase 11, D-188, D-189, D-202). A real Hyprland application window (not an
// in-shell layer overlay), exactly like dots-hyprland: launched as its own
// Quickshell instance with `qs -p ~/.config/quickshell/shell/settings.qml`
// from Super+Comma (keybinds.lua) and the control center settings button, and
// floated by the Hyprland window rule matching the title (rules.lua). Closes
// on Esc or the close button; closing quits the process. Organised like dots-hyprland
// `settings.qml` into 8 pages (SETTINGS-1, D-188, D-191):
//   Quick        wallpaper preview/choose, dark/light preference buttons,
//                palette scheme, transparency, blur, bar style (D-20, D-170, D-184)
//   General      audio protection, battery warnings/auto-suspend/sounds,
//                interface language, AI policy (No/Yes/Local only), time
//                format, seconds, NTP, timezone (D-196, D-215; Gemini
//                translation generator removed — D-200)
//   Bar          dots BarConfig parity — unread count, positioning (bar
//                position, auto-hide, corner style, group style), tray
//                pin/tint, utility buttons, workspace indicator options,
//                tooltips click-to-show and DND (D-197); top-left icon is
//                config-only (topLeftIcon in settings.json, D-186 — dots has
//                no Settings UI control for it)
//   Background   dots BackgroundConfig parity — parallax, clock widget
//                (cookie/digital + quote) and weather widget (D-201).
//                Wallpaper choice/scheme live on Quick (dots QuickConfig);
//                accent colour, wallpaper folder and palette regeneration
//                are config-only in settings.json like dots (D-186, D-201)
//   Interface    dots InterfaceConfig parity — cheat sheet, dock, lock
//                screen, notifications, overlays, region selector, sidebars,
//                OSD, overview, wallpaper selector, fonts (D-205, D-206)
//   Services     dots ServicesConfig parity — AI (system prompt — D-215),
//                Networking (user agent), Resources (polling interval), Save
//                paths (video recording / screenshot), Search (sloppy mode,
//                prefixes, web search base URL), Weather (D-201, D-212);
//                Music Recognition skipped (no backing service — D-212);
//                default apps and OCR language are config-only since D-212
//   Advanced     dots AdvancedConfig parity — Color generation section
//                (Shell & utilities / Qt apps / Terminal switches, force
//                dark, terminal harmony / harmonize threshold / foreground
//                boost; D-213; state path copy stays on Quick + rail FAB)
//   About        distro logo, OS, kernel, hardware summary (read-only)
// Ctrl+PageUp/PageDown (or Ctrl+Tab) switch pages, as in dots-hyprland. Like
// the dots settings window there is no search field (D-191 removed the
// SETTINGS-1 search to match it; Esc or the close button closes the window).
//
// Styling follows the dots settings window (D-189): 1100 × 750 card with 8 px
// padding, a 56 px navigation rail (expand/collapse button, Config-path FAB,
// 56 px icon-above-label rail buttons with a sliding secondaryContainer pill),
// and a surfaceContainerLow content card (10 px radius) holding a 600 px page
// column with 20 px margins (top included, dots ContentPage), 30 px section
// spacing and the dots widgets — ConfigSection,
// ConfigSubsection, ConfigSwitch, ConfigSpinBox, ConfigSelectionArray,
// ConfigSlider, ConfigButton, FilledTextField, NoticeBox — plus the dots page
// fade/slide transition.
// Shell/Hyprland preferences persist in ~/.config/quickshell-state/settings.json
// (shell.json for the bar style) and apply live without restarting (SETTINGS-3/4).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

ApplicationWindow {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")

    visible: true
    onClosing: Qt.quit()
    title: "my-arch-linux Settings"
    minimumWidth: 750
    minimumHeight: 500
    width: Tokens.settingsWidth
    height: Tokens.settingsHeight
    color: Theme.c.colLayer0

    readonly property var categoryIndex: [
        { key: "quick", title: Translation.tr("Quick"), icon: "tune" },
        { key: "general", title: Translation.tr("General"), icon: "settings" },
        { key: "bar", title: Translation.tr("Bar"), icon: "desktop_windows" },
        { key: "background", title: Translation.tr("Background"), icon: "wallpaper" },
        { key: "interface", title: Translation.tr("Interface"), icon: "widgets" },
        { key: "services", title: Translation.tr("Services"), icon: "apps" },
        { key: "advanced", title: Translation.tr("Advanced"), icon: "settings_applications" },
        { key: "about", title: Translation.tr("About"), icon: "info" }
    ]

    property string selectedKey: "quick"
    // Page currently rendered: switches at the midpoint of the dots fade/slide
    // page transition (pageSwitchAnim).
    property string pageKey: "quick"
    property real pageTopMargin: 0
    // Navigation rail expanded (150 px) or collapsed to icons (56 px).
    property bool railExpanded: true
    property bool copiedPath: false
    property string errorText: ""
    property string infoText: ""

    // Drafts for slider/fields (applied on release / Enter)
    property string tzDraft: ""
    property int batteryLowDraft: 15
    property int batteryCriticalDraft: 7
    property int batteryFullDraft: 101
    property int batterySuspendDraft: 3
    property int audioMaxIncreaseDraft: 10
    property int audioMaxAllowedDraft: 99
    property string bgFontFamilyDraft: ""
    property string bgQuoteDraft: ""
    property string weatherCityDraft: ""
    // Services page drafts (D-212, D-215)
    property string aiSystemPromptDraft: ""
    property string networkingUserAgentDraft: ""
    property string screenRecordSavePathDraft: ""
    property string screenSnipSavePathDraft: ""
    property string searchPrefixActionDraft: ""
    property string searchPrefixClipboardDraft: ""
    property string searchPrefixEmojisDraft: ""
    property string searchPrefixMathDraft: ""
    property string searchPrefixShellCommandDraft: ""
    property string searchPrefixWebSearchDraft: ""
    property string searchEngineBaseUrlDraft: ""
    // Interface page drafts (D-205)
    property string crosshairDraft: ""
    property string floatingImageDraft: ""
    property var monitorNames: []
    // Installed font families for the Fonts dropdowns (D-208), from
    // `fc-list : family`; the configured value is always included so the
    // dropdown still shows a family that is currently not installed.
    property var fontFamilies: []

    // Overview keybind read from `hyprctl binds -j` (D-210): the Interface
    // section tooltip follows the live bind, not a hard-coded Super+Tab.
    property string overviewShortcut: ""
    readonly property string overviewTooltip: overviewShortcut !== ""
        ? "Press " + overviewShortcut + " to open the Overview (right-click a workspace slot in the bar also works)"
        : "Open the Overview with the bound keybind (right-click a workspace slot in the bar also works)"

    // System state
    property string timezone: ""
    property bool ntp: false
    property bool tzLoaded: false
    property var about: ({})

    readonly property int selectedRailIndex: {
        var f = categoryIndex
        for (var i = 0; i < f.length; i++) {
            if (f[i].key === selectedKey)
                return i
        }
        return 0
    }

    readonly property var paletteOptions: {
        var out = []
        var src = ShellSettings.paletteSchemeOptions
        for (var i = 0; i < src.length; i++)
            out.push({
                value: String(src[i].key),
                label: String(src[i].label)
            })
        return out
    }
    readonly property var barStyleOptions: [
        {
            value: Tokens.barStyleHug, label: "Hug", icon: "line_curve",
            tooltip: "Full-width bar with rounded inner corners",
        },
        {
            value: Tokens.barStyleFloat, label: "Float", icon: "page_header",
            tooltip: "Bar inset from the screen edge with a border",
        },
        {
            value: Tokens.barStylePlain, label: "Rect", icon: "toolbar",
            tooltip: "Full-width square bar",
        }
    ]
    // Bar page selectors (SETTINGS-2, D-197 — dots BarConfig.qml).
    readonly property var autoHideOptions: [
        { value: false, label: Translation.tr("No"), icon: "close" },
        { value: true, label: Translation.tr("Yes"), icon: "check" }
    ]
    readonly property var groupStyleOptions: [
        {
            value: false, label: Translation.tr("Pills"), icon: "location_chip",
            tooltip: "Grouped panels with a layer-1 background",
        },
        {
            value: true, label: Translation.tr("Line-separated"), icon: "split_scene",
            tooltip: "Borderless items separated by a thin line",
        }
    ]
    readonly property var barPositionOptions: [
        {
            value: Tokens.barPositionTop, label: "Top", icon: "arrow_upward",
            tooltip: "Bar along the top edge (default)",
        },
        {
            value: Tokens.barPositionLeft, label: "Left", icon: "arrow_back",
            tooltip: "Vertical bar on the left edge",
        },
        {
            value: Tokens.barPositionBottom, label: "Bottom", icon: "arrow_downward",
            tooltip: "Bar along the bottom edge",
        },
        {
            value: Tokens.barPositionRight, label: "Right", icon: "arrow_forward",
            tooltip: "Vertical bar on the right edge",
        }
    ]
    readonly property var screenRoundingOptions: [
        {
            value: 0, label: "No", icon: "close",
            tooltip: "No rounded screen corners",
        },
        {
            value: 1, label: "Yes", icon: "check",
            tooltip: "Always round the screen corners",
        },
        {
            value: 2, label: "When not fullscreen", icon: "fullscreen_exit",
            tooltip: "Round the screen corners except while a window is fullscreen",
        }
    ]
    // General → Time format (SETTINGS-2, D-196 — dots time.format).
    readonly property var timeFormatOptions: [
        { value: "hh:mm", label: "24h" },
        { value: "h:mm ap", label: "12h am/pm" },
        { value: "h:mm AP", label: "12h AM/PM" }
    ]
    // Background page options (SETTINGS-2, D-201 — dots BackgroundConfig.qml).
    readonly property var bgPlacementOptions: [
        { value: "free", label: Translation.tr("Draggable"), icon: "drag_pan" },
        { value: "leastBusy", label: Translation.tr("Least busy"), icon: "category" },
        { value: "mostBusy", label: Translation.tr("Most busy"), icon: "shapes" }
    ]
    readonly property var bgClockStyleOptions: [
        { value: "digital", label: Translation.tr("Digital"), icon: "timer_10" },
        { value: "cookie", label: Translation.tr("Cookie"), icon: "cookie" }
    ]
    readonly property var bgDialStyleOptions: [
        { value: "none", label: "", icon: "block" },
        { value: "dots", label: Translation.tr("Dots"), icon: "graph_6" },
        { value: "full", label: Translation.tr("Full"), icon: "history_toggle_off" },
        { value: "numbers", label: Translation.tr("Numbers"), icon: "counter_1" }
    ]
    readonly property var bgHourHandOptions: [
        { value: "hide", label: "", icon: "block" },
        { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
        { value: "hollow", label: Translation.tr("Hollow"), icon: "circle" },
        { value: "fill", label: Translation.tr("Fill"), icon: "eraser_size_5" }
    ]
    readonly property var bgMinuteHandOptions: [
        { value: "hide", label: "", icon: "block" },
        { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
        { value: "thin", label: Translation.tr("Thin"), icon: "line_end" },
        { value: "medium", label: Translation.tr("Medium"), icon: "eraser_size_2" },
        { value: "bold", label: Translation.tr("Bold"), icon: "eraser_size_4" }
    ]
    readonly property var bgSecondHandOptions: [
        { value: "hide", label: "", icon: "block" },
        { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
        { value: "line", label: Translation.tr("Line"), icon: "line_end" },
        { value: "dot", label: Translation.tr("Dot"), icon: "adjust" }
    ]
    readonly property var bgDateStyleOptions: [
        { value: "hide", label: "", icon: "block" },
        { value: "bubble", label: Translation.tr("Bubble"), icon: "bubble_chart" },
        { value: "border", label: Translation.tr("Border"), icon: "rotate_right" },
        { value: "rect", label: Translation.tr("Rect"), icon: "rectangle" }
    ]

    // General → Interface Language (dots language.ui): Auto plus every bundled
    // translation file found by the Translation singleton.
    readonly property var languageOptions: {
        var out = [{ value: "auto", label: "Auto (System)" }]
        var langs = Translation.availableLanguages
        for (var i = 0; i < langs.length; i++)
            out.push({ value: String(langs[i]), label: String(langs[i]) })
        var current = ShellSettings.uiLanguage
        if (current !== "auto") {
            var found = false
            for (var j = 0; j < out.length; j++) {
                if (out[j].value === current)
                    found = true
            }
            if (!found)
                out.push({ value: current, label: current })
        }
        return out
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function setDarkPreference(dark) {
        ShellState.setDark(!!dark)
    }

    function refreshTz() {
        if (!tzProc.running)
            tzProc.running = true
    }

    function keybindMods(mask) {
        var parts = []
        var m = Number(mask) || 0
        if (m & 4)
            parts.push("Ctrl")
        if (m & 64)
            parts.push("Super")
        if (m & 1)
            parts.push("Shift")
        if (m & 8)
            parts.push("Alt")
        return parts
    }

    function keybindKeyLabel(key) {
        var k = String(key || "").trim()
        if (k === "")
            return "?"
        if (k.length === 1)
            return k.toUpperCase()
        var lower = k.toLowerCase()
        var names = {
            slash: "/", comma: ",", period: ".", minus: "-", equal: "=",
            space: "Space", tab: "Tab", return: "Enter", escape: "Esc"
        }
        if (names[lower] !== undefined)
            return names[lower]
        return lower.charAt(0).toUpperCase() + lower.substring(1)
    }

    function parseOverviewBind(text) {
        var list = null
        try {
            list = JSON.parse(String(text || "[]"))
        } catch (e) {
            list = null
        }
        root.overviewShortcut = ""
        if (!list || list.length === undefined)
            return
        for (var i = 0; i < list.length; i++) {
            var b = list[i] || {}
            var arg = String(b.arg || "")
            var desc = String(b.description || "").toLowerCase()
            if (arg.indexOf("toggle overview") < 0 && desc.indexOf("overview") < 0)
                continue
            var parts = keybindMods(b.modmask)
            parts.push(keybindKeyLabel(b.key))
            root.overviewShortcut = parts.join(" + ")
            return
        }
    }

    function refreshBinds() {
        if (!bindsProc.running)
            bindsProc.running = true
    }

    function refreshAbout() {
        if (!aboutProc.running)
            aboutProc.running = true
    }

    function openCategory(key) {
        selectedKey = key
        errorText = ""
    }

    function applyTimezone() {
        var tz = String(tzDraft || "").trim()
        errorText = ""
        infoText = ""
        if (tz === "")
            return
        if (!/^[A-Za-z0-9_+\-]+(\/[A-Za-z0-9_+\-]+)*$/.test(tz)) {
            errorText = "Invalid timezone name — use a name like Europe/Berlin"
            return
        }
        tzSetProc.command = ["sh", "-c", "timedatectl set-timezone " + shellQuote(tz)]
        tzSetProc.running = true
    }

    function setNtp(value) {
        errorText = ""
        infoText = ""
        ntpProc.command = ["sh", "-c", "timedatectl set-ntp " + (value ? "true" : "false")]
        ntpProc.running = true
    }

    function syncDrafts() {
        batteryLowDraft = ShellSettings.batteryLowThreshold
        batteryCriticalDraft = ShellSettings.batteryCriticalThreshold
        batteryFullDraft = ShellSettings.batteryFullThreshold
        batterySuspendDraft = ShellSettings.batterySuspendThreshold
        audioMaxIncreaseDraft = ShellSettings.audioProtectionMaxIncrease
        audioMaxAllowedDraft = ShellSettings.audioProtectionMaxAllowed
        bgFontFamilyDraft = ShellSettings.bgDigitalFontFamily
        bgQuoteDraft = ShellSettings.bgClockQuoteText
        weatherCityDraft = ShellSettings.weatherCity
        crosshairDraft = ShellSettings.crosshairCode
        floatingImageDraft = ShellSettings.overlayFloatingImageSource
        aiSystemPromptDraft = ShellSettings.aiSystemPrompt
        networkingUserAgentDraft = ShellSettings.networkingUserAgent
        screenRecordSavePathDraft = ShellSettings.screenRecordSavePath
        screenSnipSavePathDraft = ShellSettings.screenSnipSavePath
        searchPrefixActionDraft = ShellSettings.searchPrefixAction
        searchPrefixClipboardDraft = ShellSettings.searchPrefixClipboard
        searchPrefixEmojisDraft = ShellSettings.searchPrefixEmojis
        searchPrefixMathDraft = ShellSettings.searchPrefixMath
        searchPrefixShellCommandDraft = ShellSettings.searchPrefixShellCommand
        searchPrefixWebSearchDraft = ShellSettings.searchPrefixWebSearch
        searchEngineBaseUrlDraft = ShellSettings.searchEngineBaseUrl
    }

    // Fonts dropdown options (D-208): installed families plus the configured
    // family for that slot when it is missing from the list.
    readonly property var fontMainOptions: root.fontOptionsFor(ShellSettings.fontMainFamily)
    readonly property var fontNumbersOptions: root.fontOptionsFor(ShellSettings.fontNumbersFamily)
    readonly property var fontTitleOptions: root.fontOptionsFor(ShellSettings.fontTitleFamily)
    readonly property var fontMonospaceOptions: root.fontOptionsFor(ShellSettings.fontMonospaceFamily)
    readonly property var fontIconNerdOptions: root.fontOptionsFor(ShellSettings.fontIconNerdFamily)
    readonly property var fontReadingOptions: root.fontOptionsFor(ShellSettings.fontReadingFamily)
    readonly property var fontExpressiveOptions: root.fontOptionsFor(ShellSettings.fontExpressiveFamily)

    function fontOptionsFor(current) {
        var out = []
        var seen = ({})
        var cur = String(current || "").trim()
        if (cur !== "") {
            out.push(cur)
            seen[cur] = true
        }
        var list = root.fontFamilies || []
        for (var i = 0; i < list.length; i++) {
            var name = String(list[i])
            if (name !== "" && !seen[name]) {
                out.push(name)
                seen[name] = true
            }
        }
        return out
    }

    function refreshFonts() {
        if (!fontsProc.running)
            fontsProc.running = true
    }

    function updateCrosshair(value) {
        if (root.crosshairDraft === value)
            return
        root.crosshairDraft = value
        ShellSettings.setCrosshairCode(value)
    }

    function updateFloatingImage(value) {
        if (root.floatingImageDraft === value)
            return
        root.floatingImageDraft = value
        ShellSettings.setOverlayFloatingImageSource(value)
    }

    // Monitor list for the notification force-monitor picker (D-207):
    // prefer the live Hyprland monitor names so it works without typing.
    readonly property var monitorOptions: {
        var out = []
        for (var i = 0; i < monitorNames.length; i++)
            out.push({ label: String(monitorNames[i]), value: String(monitorNames[i]) })
        return out
    }

    function refreshMonitors() {
        if (!monitorsProc.running)
            monitorsProc.running = true
    }

    function updateBgFontFamily(value) {
        if (root.bgFontFamilyDraft === value)
            return
        root.bgFontFamilyDraft = value
        ShellSettings.setBgDigitalFontFamily(value)
    }

    function updateBgQuote(value) {
        if (root.bgQuoteDraft === value)
            return
        root.bgQuoteDraft = value
        ShellSettings.setBgClockQuoteText(value)
    }

    function updateWeatherCity(value) {
        if (root.weatherCityDraft === value)
            return
        root.weatherCityDraft = value
        ShellSettings.setWeatherCity(value)
    }

    // Services page field handlers (D-212, D-215).
    function updateAiSystemPrompt(value) {
        if (root.aiSystemPromptDraft === value)
            return
        root.aiSystemPromptDraft = value
        ShellSettings.setAiSystemPrompt(value)
    }

    function updateNetworkingUserAgent(value) {
        if (root.networkingUserAgentDraft === value)
            return
        root.networkingUserAgentDraft = value
        ShellSettings.setNetworkingUserAgent(value)
    }

    function updateScreenRecordSavePath(value) {
        if (root.screenRecordSavePathDraft === value)
            return
        root.screenRecordSavePathDraft = value
        ShellSettings.setScreenRecordSavePath(value)
    }

    function updateScreenSnipSavePath(value) {
        if (root.screenSnipSavePathDraft === value)
            return
        root.screenSnipSavePathDraft = value
        ShellSettings.setScreenSnipSavePath(value)
    }

    function updateSearchPrefix(which, value) {
        var draft = "searchPrefix" + which.charAt(0).toUpperCase() + which.slice(1) + "Draft"
        if (root[draft] === value)
            return
        root[draft] = value
        ShellSettings.setSearchPrefix(which, value)
    }

    function updateSearchEngineBaseUrl(value) {
        if (root.searchEngineBaseUrlDraft === value)
            return
        root.searchEngineBaseUrlDraft = value
        ShellSettings.setSearchEngineBaseUrl(value)
    }

    // --- Page cycling (dots-hyprland Ctrl+PageUp/PageDown/Tab) ---------------

    function cycleCategory(delta) {
        var f = categoryIndex
        if (f.length === 0)
            return
        var idx = 0
        for (var i = 0; i < f.length; i++) {
            if (f[i].key === selectedKey)
                idx = i
        }
        var next = (idx + delta + f.length) % f.length
        openCategory(f[next].key)
    }

    function copySettingsPath() {
        Quickshell.clipboardText = ShellSettings.settingsPath
        errorText = ""
        infoText = "Settings path copied: " + ShellSettings.settingsPath
        copiedPath = true
        copyResetTimer.restart()
    }

    Component.onCompleted: {
        pageSwitchAnim.stop()
        pagePane.opacity = 1
        pageTopMargin = 0
        pageKey = "quick"
        selectedKey = "quick"
        errorText = ""
        infoText = ""
        copiedPath = false
        tzDraft = timezone
        syncDrafts()
        refreshTz()
        refreshMonitors()
        refreshFonts()
        refreshAbout()
        refreshBinds()
        // No search field to hold focus (D-191): give it to the card so
        // Ctrl+PageUp/PageDown cycling and Esc work.
        Qt.callLater(() => settingsCard.forceActiveFocus())
    }

    onSelectedKeyChanged: {
        if (selectedKey === pageKey)
            return
        if (selectedKey === "interface") {
            refreshMonitors()
            refreshFonts()
            refreshBinds()
        }
        pageSwitchAnim.restart()
    }

    onActiveChanged: {
        if (active)
            refreshBinds()
    }

    // Dots-hyprland settings page transition (D-189): fade out 100 ms, swap
    // the page while offset 20 px down, then fade in over 200 ms sliding up.
    SequentialAnimation {
        id: pageSwitchAnim

        NumberAnimation {
            target: pagePane
            property: "opacity"
            from: 1
            to: 0
            duration: Theme.motion(Tokens.settingsPageSwitchExit)
        }
        ScriptAction {
            script: root.pageKey = root.selectedKey
        }
        ScriptAction {
            script: root.pageTopMargin = Tokens.settingsPageSwitchSlide
        }
        ParallelAnimation {
            NumberAnimation {
                target: pagePane
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.motion(Tokens.settingsPageSwitchEnter)
            }
            NumberAnimation {
                target: root
                property: "pageTopMargin"
                to: 0
                duration: Theme.motion(Tokens.settingsPageSwitchEnter)
            }
        }
    }

    Timer {
        id: copyResetTimer
        interval: 1500
        repeat: false
        onTriggered: root.copiedPath = false
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: root.refreshTz()
    }

    Process {
        id: tzProc
        command: ["sh", "-c", "timedatectl show -p Timezone -p NTP 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line.indexOf("Timezone=") === 0) {
                        root.timezone = line.substring(9)
                        if (root.tzDraft === "" || !root.tzLoaded)
                            root.tzDraft = root.timezone
                        root.tzLoaded = true
                    } else if (line.indexOf("NTP=") === 0) {
                        var v = line.substring(4).toLowerCase()
                        root.ntp = (v === "yes" || v === "true" || v === "1")
                    }
                }
            }
        }
    }

    Process {
        id: tzSetProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
                else
                    root.infoText = "Timezone applied"
            }
        }
        onExited: root.refreshTz()
    }

    Process {
        id: ntpProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
            }
        }
        onExited: root.refreshTz()
    }

    Process {
        id: fontsProc
        command: ["sh", "-c", "fc-list : family"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                var names = []
                var seen = ({})
                for (var i = 0; i < lines.length; i++) {
                    var parts = lines[i].split(",")
                    for (var j = 0; j < parts.length; j++) {
                        var name = parts[j].trim()
                        if (name !== "" && !seen[name]) {
                            seen[name] = true
                            names.push(name)
                        }
                    }
                }
                names.sort(function (a, b) {
                    return a.toLowerCase().localeCompare(b.toLowerCase())
                })
                root.fontFamilies = names
            }
        }
    }

    Process {
        id: monitorsProc
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var list = null
                try {
                    list = JSON.parse(String(this.text || "[]"))
                } catch (e) {
                    list = null
                }
                var names = []
                if (list && list.length !== undefined) {
                    for (var i = 0; i < list.length; i++) {
                        var name = String((list[i] && list[i].name) || "")
                        if (name !== "" && names.indexOf(name) < 0)
                            names.push(name)
                    }
                }
                if (names.length === 0) {
                    var screens = Quickshell.screens || []
                    for (var s = 0; s < screens.length; s++) {
                        var sn = String(screens[s].name || "")
                        if (sn !== "" && names.indexOf(sn) < 0)
                            names.push(sn)
                    }
                }
                root.monitorNames = names
            }
        }
    }

    Process {
        id: bindsProc
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parseOverviewBind(this.text)
        }
    }

    Process {
        id: aboutProc
        command: ["sh", "-c",
            ". /etc/os-release 2>/dev/null; "
            + "printf 'os=%s\\n' \"${PRETTY_NAME:-Arch Linux}\"; "
            + "printf 'kernel=%s\\n' \"$(uname -r)\"; "
            + "printf 'hostname=%s\\n' \"$(hostnamectl --static 2>/dev/null || hostname)\"; "
            + "printf 'vendor=%s\\n' \"$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)\"; "
            + "printf 'product=%s\\n' \"$(cat /sys/class/dmi/id/product_name 2>/dev/null)\"; "
            + "printf 'cpu=%s\\n' \"$(awk -F': ' '/^model name/{print $2; exit}' /proc/cpuinfo)\"; "
            // GPU: VGA/3D/display controllers from PCI, vendor + model.
            + "printf 'graphics=%s\\n' \"$(lspci -mm 2>/dev/null | awk -F'\"' '/(VGA compatible controller|3D controller|Display controller)/ {g = g (g != \"\" ? \", \" : \"\") $4 \" \" $6} END{print g}')\"; "
            // RAM: installed capacity from the kernel memory blocks (includes
            // firmware/iGPU-reserved memory); /proc/meminfo MemTotal as fallback.
            + "printf 'memory=%s\\n' \"$(n=$(ls -d /sys/devices/system/memory/memory[0-9]* 2>/dev/null | wc -l); b=$(cat /sys/devices/system/memory/block_size_bytes 2>/dev/null); if [ \"$n\" -gt 0 ] && [ -n \"$b\" ]; then awk -v n=\"$n\" -v b=\"$b\" 'BEGIN{v=strtonum(\"0x\" b)*(n+0)/1073741824; if (v - int(v) < 0.05) printf \"%d GiB\", int(v+0.5); else printf \"%.1f GiB\", v}'; else awk '/MemTotal/{v=$2/1048576; printf \"%d GiB\", int(v+0.999)}' /proc/meminfo; fi)\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var map = {}
                var lines = String(this.text || "").split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    var eq = line.indexOf("=")
                    if (eq > 0)
                        map[line.substring(0, eq)] = line.substring(eq + 1)
                }
                root.about = map
            }
        }
    }

    Rectangle {
        id: settingsCard
        anchors.fill: parent
        color: "transparent"
        clip: true
        focus: true

        // Page cycling like the dots-hyprland settings window; Esc closes the
        // window (dots `root.close()`) since there is no search field to
        // handle it.
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                root.close()
                event.accepted = true
                return
            }
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_PageDown || event.key === Qt.Key_Tab) {
                    root.cycleCategory(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_Backtab) {
                    root.cycleCategory(-1)
                    event.accepted = true
                }
            }
        }
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.settingsPadding
            spacing: Tokens.settingsPadding

            // --- Titlebar (dots settings.qml, D-190, D-191): centered 22 px
            //     title in the title font (550 weight, colOnLayer0) and a 35 px
            //     circular close button on the right; no icon and no search
            //     field (dots has none — D-191) --------------------------
            Item {
                Layout.fillWidth: true
                implicitHeight: Math.max(titleText.implicitHeight, closeButton.implicitHeight)

                Text {
                    id: titleText
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: Translation.tr("Settings")
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                // Dots window close button: 35 px circle with a 20 px symbol,
                // layer-1 hover/active state and a clipped ripple (D-190,
                // D-193); dots has no tooltip on it.
                Rectangle {
                    id: closeButton
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    implicitWidth: Tokens.settingsButtonHeight
                    implicitHeight: Tokens.settingsButtonHeight
                    radius: Tokens.radiusFull
                    color: closeMouse.pressed ? Theme.c.colLayer1Active
                        : (closeMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }
                    Ripple {
                        id: closeRipple
                        anchors.fill: parent
                        radius: closeButton.radius
                        color: Theme.c.colLayer1Active
                    }
                    Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: Tokens.iconSize
                        color: Theme.c.colOnLayer0
                    }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: (mouse) => closeRipple.fire(mouse.x, mouse.y)
                        onReleased: closeRipple.release()
                        onCanceled: closeRipple.release()
                        onClicked: root.close()
                    }
                }
            }

            // --- Navigation rail + content card (dots settings window) -------
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.settingsPadding

                // Navigation rail: expand button, Config-path FAB, 56 px page
                // buttons with a sliding pill highlight, hints and feedback.
                ColumnLayout {
                    id: rail
                    // The FAB tooltip (the only rail tooltip dots has) sits
                    // to the right of the rail; keep it above the content
                    // card sibling (D-193).
                    z: 1
                    Layout.preferredWidth: root.railExpanded
                        ? Tokens.settingsRailExpandedWidth : Tokens.settingsRailWidth
                    Layout.fillWidth: false
                    Layout.fillHeight: true
                    // dots navRailWrapper: Layout.margins 5 on all sides.
                    Layout.margins: Tokens.settingsRailWrapperMargin
                    spacing: Tokens.settingsRailGap

                    RailExpandButton {
                        // dots NavigationRailExpandButton: Layout.alignment
                        // AlignLeft + leftMargin 8, so the 40 px circle stays
                        // 40 px wide instead of stretching across the rail.
                        Layout.alignment: Qt.AlignLeft
                        Layout.leftMargin: Tokens.settingsPadding
                    }

                    RailFab {
                        expanded: root.railExpanded
                        copied: root.copiedPath
                        // dots FloatingActionButton in settings.qml: left
                        // click opens the config file externally, right
                        // click copies its path.
                        onClicked: Qt.openUrlExternally(ShellSettings.settingsPath)
                        onAltClicked: root.copySettingsPath()
                    }

                    // Page buttons with the sliding secondaryContainer pill
                    // (dots NavigationRailTabArray + NavigationRailButton).
                    Item {
                        Layout.fillWidth: true
                        Layout.topMargin: Tokens.settingsRailTabsTopMargin
                        implicitHeight: railButtons.implicitHeight

                        Rectangle {
                            id: railHighlight
                            y: railButtons.y + Tokens.settingsRailButtonSize * root.selectedRailIndex
                                + (root.railExpanded ? 0 : (Tokens.settingsRailButtonSize - Tokens.settingsRailHighlightHeight) / 2)
                            // Scan the buttons rather than Repeater.itemAt():
                            // itemAt() is not reactive and returns null before
                            // the delegates exist on first open, which left the
                            // pill 56 px wide (a circle when expanded) with the
                            // label overflowing it.
                            width: {
                                var selected = null
                                for (var i = 0; i < railButtons.children.length; i++) {
                                    var c = railButtons.children[i]
                                    if (c.toggled)
                                        selected = c
                                }
                                return selected ? selected.implicitWidth
                                    : Tokens.settingsRailButtonSize
                            }
                            height: root.railExpanded ? Tokens.settingsRailButtonSize : Tokens.settingsRailHighlightHeight
                            radius: Tokens.radiusFull
                            color: Theme.c.colSecondaryContainer
                            // Dots NavigationRailTabArray animates only the
                            // pill's top margin (expressiveFastSpatial);
                            // width / height update instantly.
                            Behavior on y {
                                NumberAnimation {
                                    duration: Theme.motion(Tokens.durationFastSpatial)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: [0.42, 1.67, 0.21, 0.90, 1, 1]
                                }
                            }
                        }

                        Column {
                            id: railButtons
                            anchors.top: parent.top
                            anchors.left: parent.left
                            spacing: 0

                            Repeater {
                                id: railRepeater
                                model: root.categoryIndex
                                delegate: RailButton {
                                    required property var modelData
                                    required property int index
                                    icon: String(modelData.icon)
                                    text: String(modelData.title)
                                    expanded: root.railExpanded
                                    toggled: root.selectedKey === String(modelData.key)
                                    onClicked: root.openCategory(String(modelData.key))
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Text {
                        visible: root.errorText !== ""
                        Layout.fillWidth: true
                        text: root.errorText
                        wrapMode: Text.Wrap
                        color: Theme.c.colError
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: root.infoText !== "" && root.errorText === ""
                        Layout.fillWidth: true
                        text: root.infoText
                        wrapMode: Text.Wrap
                        color: Theme.c.colSuccess
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }

                // Content card: surfaceContainerLow, 10 px radius (dots
                // settings content container).
                Rectangle {
                    id: contentCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Tokens.settingsContentRadius
                    color: Theme.c.colSurfaceContainerLow
                    clip: true

                    Flickable {
                        id: pagePane
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: pageColumn.implicitHeight + Tokens.settingsPageBottomPadding
                            + Tokens.settingsPageMargin + root.pageTopMargin
                        clip: true
                        boundsBehavior: Flickable.DragOverBounds

                        ColumnLayout {
                            id: pageColumn
                            x: Math.floor((pagePane.width - width) / 2)
                            // dots ContentPage anchors the column top with
                            // anchors.margins 20: 20 px top inset, plus the
                            // 20 px slide offset during the page transition.
                            y: Tokens.settingsPageMargin + root.pageTopMargin
                            width: Math.min(Tokens.settingsPageWidth, pagePane.width - Tokens.settingsPageMargin * 2)
                            spacing: Tokens.settingsPageSpacing

                        // ============ Quick =================================
                        ColumnLayout {
                            visible: root.pageKey === "quick"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "format_paint"
                                title: "Wallpaper & Colors"

                                // dots QuickConfig RowLayout: 5 px gap between
                                // the 340 × 200 preview and the tile column.
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.gapSmall

                                    Rectangle {
                                        implicitWidth: 340
                                        implicitHeight: 200
                                        radius: Tokens.radiusNormal
                                        color: Theme.c.colLayer1
                                        clip: true

                                        Image {
                                            id: wallpaperPreview
                                            anchors.fill: parent
                                            visible: ShellSettings.wallpaper !== ""
                                            source: ShellSettings.wallpaper !== ""
                                                ? encodeURI("file://" + ShellSettings.wallpaper) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: false
                                            // A plain Rectangle clip is rectangular;
                                            // mask the image to the preview's corner
                                            // radius (dots StyledImage + OpacityMask).
                                            layer.enabled: true
                                            layer.effect: OpacityMask {
                                                maskSource: Rectangle {
                                                    width: wallpaperPreview.width
                                                    height: wallpaperPreview.height
                                                    radius: Tokens.radiusNormal
                                                }
                                            }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: ShellSettings.wallpaper === ""
                                            text: "No wallpaper"
                                            color: Theme.c.colSubtext
                                            font.family: Tokens.fontMain
                                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                            font.weight: Tokens.weightBody
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.gapSmall

                                        ConfigButton {
                                            Layout.fillWidth: true
                                            icon: "wallpaper"
                                            text: "Choose file"
                                            tooltip: "Pick wallpaper image on your system (Super + Shift + W)"
                                            shortcutKeys: ["Super", "Shift", "W"]
                                            onClicked: Quickshell.execDetached(["qs", "-c", "shell", "ipc", "call", "shell", "open", "wallpaper"])
                                        }
                                        // dots QuickConfig: the light/dark
                                        // tiles fill the remaining height of
                                        // the 200 px preview column.
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: Tokens.gapSmall
                                            uniformCellSizes: true

                                            LightDarkButton {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                dark: false
                                                onClicked: root.setDarkPreference(false)
                                            }
                                            LightDarkButton {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                dark: true
                                                onClicked: root.setDarkPreference(true)
                                            }
                                        }
                                    }
                                }

                                ConfigSelectionArray {
                                    options: root.paletteOptions
                                    currentValue: ShellSettings.paletteScheme
                                    onSelected: (value) => ShellSettings.setPaletteScheme(String(value))
                                }
                                ConfigSwitch {
                                    icon: "ev_shadow"
                                    text: "Transparency"
                                    checked: ShellSettings.transparency
                                    onToggled: (value) => ShellSettings.setTransparency(value)
                                }
                                ConfigSwitch {
                                    icon: "blur_on"
                                    text: "Blur"
                                    checked: ShellSettings.blur
                                    onToggled: (value) => ShellSettings.setBlur(value)
                                }
                            }

                            ConfigSection {
                                icon: "screenshot_monitor"
                                title: "Bar & screen"

                                ConfigRow {
                                    ConfigSubsection {
                                        title: "Bar position"

                                        ConfigSelectionArray {
                                            options: root.barPositionOptions
                                            currentValue: ShellState.barPosition
                                            onSelected: (value) => ShellState.setBarPosition(String(value))
                                        }
                                    }

                                    ConfigSubsection {
                                        title: "Bar style"

                                        ConfigSelectionArray {
                                            options: root.barStyleOptions
                                            currentValue: ShellState.barStyle
                                            onSelected: (value) => ShellState.setBarStyle(String(value))
                                        }
                                    }
                                }

                                ConfigRow {
                                    ConfigSubsection {
                                        title: "Screen round corner"

                                        ConfigSelectionArray {
                                            options: root.screenRoundingOptions
                                            currentValue: ShellSettings.fakeScreenRounding
                                            onSelected: (value) => ShellSettings.setFakeScreenRounding(Number(value))
                                        }
                                    }
                                }

                            }

                            NoticeBox {
                                text: "Not all options are available in this settings window (SETTINGS-1). Shell preferences are stored in " + ShellSettings.settingsPath + "."
                                // dots QuickConfig NoticeBox right-aligns
                                // the Copy path action with a spacer.
                                Item { Layout.fillWidth: true }
                                ConfigButton {
                                    flat: true
                                    icon: root.copiedPath ? "check" : "content_copy"
                                    text: root.copiedPath ? "Path copied" : "Copy path"
                                    onClicked: root.copySettingsPath()
                                }
                            }
                        }

                        // ============ General ===============================
                        ColumnLayout {
                            visible: root.pageKey === "general"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            // dots GeneralConfig Audio (D-196): earbang
                            // protection switch + max increase / volume cap.
                            ConfigSection {
                                icon: "volume_up"
                                title: Translation.tr("Audio")

                                ConfigSwitch {
                                    icon: "hearing"
                                    text: Translation.tr("Earbang protection")
                                    checked: ShellSettings.audioProtection
                                    tooltip: "Prevents abrupt increments and restricts volume limit"
                                    onToggled: (value) => ShellSettings.setAudioProtection(value)
                                }
                                ConfigRow {
                                    uniform: true
                                    enabled: ShellSettings.audioProtection

                                    ConfigSpinBox {
                                        icon: "arrow_warm_up"
                                        text: Translation.tr("Max allowed increase")
                                        value: root.audioMaxIncreaseDraft
                                        from: 0
                                        to: 100
                                        stepSize: 2
                                        onEdited: (value) => {
                                            root.audioMaxIncreaseDraft = value
                                            ShellSettings.setAudioProtectionMaxIncrease(value)
                                        }
                                    }
                                    ConfigSpinBox {
                                        icon: "vertical_align_top"
                                        text: Translation.tr("Volume limit")
                                        value: root.audioMaxAllowedDraft
                                        from: 0
                                        to: 154
                                        stepSize: 2
                                        onEdited: (value) => {
                                            root.audioMaxAllowedDraft = value
                                            ShellSettings.setAudioProtectionMaxAllowed(value)
                                        }
                                    }
                                }
                            }

                            // dots GeneralConfig Battery + the remaining Sounds
                            // toggle (D-196): low/critical/full warnings,
                            // automatic suspend and the sound switch.
                            ConfigSection {
                                icon: "battery_android_full"
                                title: Translation.tr("Battery")

                                ConfigRow {
                                    uniform: true

                                    ConfigSpinBox {
                                        icon: "warning"
                                        text: Translation.tr("Low warning")
                                        value: root.batteryLowDraft
                                        from: 0
                                        to: 100
                                        stepSize: 5
                                        onEdited: (value) => {
                                            root.batteryLowDraft = value
                                            ShellSettings.setBatteryLowThreshold(value)
                                        }
                                    }
                                    ConfigSpinBox {
                                        icon: "dangerous"
                                        text: Translation.tr("Critical warning")
                                        value: root.batteryCriticalDraft
                                        from: 0
                                        to: 100
                                        stepSize: 5
                                        onEdited: (value) => {
                                            root.batteryCriticalDraft = value
                                            ShellSettings.setBatteryCriticalThreshold(value)
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.settingsRowSpacing

                                    ConfigSwitch {
                                        Layout.fillWidth: true
                                        icon: "pause"
                                        text: Translation.tr("Automatic suspend")
                                        checked: ShellSettings.batteryAutomaticSuspend
                                        tooltip: "Automatically suspends the system when battery is low"
                                        onToggled: (value) => ShellSettings.setBatteryAutomaticSuspend(value)
                                    }
                                    ConfigSpinBox {
                                        Layout.fillWidth: false
                                        text: Translation.tr("at")
                                        value: root.batterySuspendDraft
                                        from: 0
                                        to: 100
                                        stepSize: 5
                                        enabled: ShellSettings.batteryAutomaticSuspend
                                        onEdited: (value) => {
                                            root.batterySuspendDraft = value
                                            ShellSettings.setBatterySuspendThreshold(value)
                                        }
                                    }
                                }
                                ConfigSpinBox {
                                    icon: "charger"
                                    text: Translation.tr("Full warning")
                                    value: root.batteryFullDraft
                                    from: 0
                                    to: 101
                                    stepSize: 5
                                    onEdited: (value) => {
                                        root.batteryFullDraft = value
                                        ShellSettings.setBatteryFullThreshold(value)
                                    }
                                }
                                ConfigSwitch {
                                    icon: "notification_sound"
                                    text: Translation.tr("Sounds")
                                    checked: ShellSettings.batterySounds
                                    tooltip: "Play sounds for battery warnings and charger plug/unplug"
                                    onToggled: (value) => ShellSettings.setBatterySounds(value)
                                }
                            }

                            // dots GeneralConfig Language (D-196): interface
                            // language selector. The Gemini translation
                            // generator was removed (D-200).
                            ConfigSection {
                                icon: "language"
                                title: Translation.tr("Language")

                                ConfigSubsection {
                                    title: Translation.tr("Interface Language")
                                    tooltip: "Select the language for the user interface.\n\"Auto\" will use your system's locale."

                                    ConfigSelectionArray {
                                        options: root.languageOptions
                                        currentValue: ShellSettings.uiLanguage
                                        onSelected: (value) => ShellSettings.setUiLanguage(String(value))
                                    }
                                }
                            }

                            // dots GeneralConfig Policies (D-215): the AI policy
                            // selector (No / Yes / Local only) gates the AI Chat
                            // sidebar tab and online models.
                            ConfigSection {
                                icon: "rule"
                                title: Translation.tr("Policies")

                                ConfigSubsection {
                                    title: Translation.tr("AI")

                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        currentValue: ShellSettings.aiChatPolicy
                                        onSelected: (value) => ShellSettings.setAiChatPolicy(Number(value))
                                        options: [
                                            { icon: "close", label: "No", value: 0 },
                                            { icon: "check", label: "Yes", value: 1 },
                                            { icon: "sync_saved_locally", label: "Local only", value: 2 }
                                        ]
                                    }
                                }
                            }

                            // dots GeneralConfig Time (D-196): second precision
                            // and the 24h / 12h format pills, plus our NTP and
                            // timezone controls.
                            ConfigSection {
                                icon: "nest_clock_farsight_analog"
                                title: Translation.tr("Time")

                                ConfigSwitch {
                                    icon: "pace"
                                    text: Translation.tr("Second precision")
                                    checked: ShellSettings.secondPrecision
                                    tooltip: "Enable if you want clocks to show seconds accurately"
                                    onToggled: (value) => ShellSettings.setSecondPrecision(value)
                                }
                                ConfigSubsection {
                                    title: Translation.tr("Format")

                                    ConfigSelectionArray {
                                        options: root.timeFormatOptions
                                        currentValue: ShellSettings.timeFormat
                                        onSelected: (value) => ShellSettings.setTimeFormat(String(value))
                                    }
                                }
                                ConfigSwitch {
                                    icon: "schedule"
                                    text: Translation.tr("Network time (NTP)")
                                    checked: root.ntp
                                    onToggled: (value) => root.setNtp(value)
                                }
                                ConfigSubsection {
                                    title: Translation.tr("Time zone")

                                    // dots GeneralConfig ConfigRow: 4 px gap,
                                    // button fills the 56 px field height.
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        FilledTextField {
                                            id: tzField
                                            Layout.fillWidth: true
                                            text: root.tzDraft
                                            placeholder: root.timezone !== ""
                                                ? root.timezone : "Europe/Berlin"
                                            onEdited: root.tzDraft = text
                                            onAccepted: root.applyTimezone()
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "check"
                                            text: Translation.tr("Apply")
                                            onClicked: root.applyTimezone()
                                        }
                                    }
                                }
                            }
                        }

                        // ============ Bar ===================================
                        ColumnLayout {
                            visible: root.pageKey === "bar"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            // dots BarConfig Notifications (D-197). Our DND
                            // switch stays in the same section so it remains
                            // reachable from settings.
                            ConfigSection {
                                icon: "notifications"
                                title: Translation.tr("Notifications")

                                ConfigSwitch {
                                    icon: "counter_2"
                                    text: Translation.tr("Unread indicator: show count")
                                    tooltip: "Show the unread notification count in the badge instead of a dot"
                                    checked: ShellSettings.barUnreadCount
                                    onToggled: (value) => ShellSettings.setBarUnreadCount(value)
                                }
                                ConfigSwitch {
                                    icon: "notifications_paused"
                                    text: "Do Not Disturb"
                                    tooltip: "Suppress notification popups (history still records them)"
                                    checked: ShellState.dnd
                                    onToggled: (value) => ShellState.setDnd(value)
                                }
                            }

                            // dots BarConfig Positioning: bar position, auto-hide,
                            // corner style and group style (D-197).
                            ConfigSection {
                                icon: "spoke"
                                title: Translation.tr("Positioning")

                                ConfigRow {
                                    ConfigSubsection {
                                        title: Translation.tr("Bar position")
                                        Layout.fillWidth: true

                                        ConfigSelectionArray {
                                            options: root.barPositionOptions
                                            currentValue: ShellState.barPosition
                                            onSelected: (value) => ShellState.setBarPosition(String(value))
                                        }
                                    }
                                    ConfigSubsection {
                                        title: Translation.tr("Automatically hide")
                                        Layout.fillWidth: false

                                        ConfigSelectionArray {
                                            options: root.autoHideOptions
                                            currentValue: ShellSettings.barAutoHide
                                            onSelected: (value) => ShellSettings.setBarAutoHide(Boolean(value))
                                        }
                                    }
                                }

                                ConfigRow {
                                    ConfigSubsection {
                                        title: Translation.tr("Corner style")
                                        Layout.fillWidth: true

                                        ConfigSelectionArray {
                                            options: root.barStyleOptions
                                            currentValue: ShellState.barStyle
                                            onSelected: (value) => ShellState.setBarStyle(String(value))
                                        }
                                    }
                                    ConfigSubsection {
                                        title: Translation.tr("Group style")
                                        Layout.fillWidth: false

                                        ConfigSelectionArray {
                                            options: root.groupStyleOptions
                                            currentValue: ShellSettings.barBorderless
                                            onSelected: (value) => ShellSettings.setBarBorderless(Boolean(value))
                                        }
                                    }
                                }

                            }

                            // dots BarConfig Tray (D-197).
                            ConfigSection {
                                icon: "shelf_auto_hide"
                                title: Translation.tr("Tray")

                                ConfigSwitch {
                                    icon: "keep"
                                    text: Translation.tr("Make icons pinned by default")
                                    tooltip: "Invert the tray pin list: pinned items leave the bar for the overflow popup"
                                    checked: ShellSettings.trayInvertPinnedItems
                                    onToggled: (value) => ShellSettings.setTrayInvertPinnedItems(value)
                                }
                                ConfigSwitch {
                                    icon: "colors"
                                    text: Translation.tr("Tint icons")
                                    tooltip: "Desaturate tray icons and tint them like the rest of the bar"
                                    checked: ShellSettings.trayMonochromeIcons
                                    onToggled: (value) => ShellSettings.setTrayMonochromeIcons(value)
                                }
                            }

                            // dots BarConfig Utility buttons (D-197). The keyboard
                            // toggle is excluded with the skipped OSK (D-50).
                            ConfigSection {
                                icon: "widgets"
                                title: Translation.tr("Utility buttons")

                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "content_cut"
                                        text: Translation.tr("Screen snip")
                                        checked: ShellSettings.barUtilShowScreenSnip
                                        onToggled: (value) => ShellSettings.setBarUtilShowScreenSnip(value)
                                    }
                                    ConfigSwitch {
                                        icon: "colorize"
                                        text: Translation.tr("Color picker")
                                        checked: ShellSettings.barUtilShowColorPicker
                                        onToggled: (value) => ShellSettings.setBarUtilShowColorPicker(value)
                                    }
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "mic"
                                        text: Translation.tr("Mic toggle")
                                        checked: ShellSettings.barUtilShowMicToggle
                                        onToggled: (value) => ShellSettings.setBarUtilShowMicToggle(value)
                                    }
                                    ConfigSwitch {
                                        icon: "dark_mode"
                                        text: Translation.tr("Dark/Light toggle")
                                        checked: ShellSettings.barUtilShowDarkModeToggle
                                        onToggled: (value) => ShellSettings.setBarUtilShowDarkModeToggle(value)
                                    }
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "speed"
                                        text: Translation.tr("Performance Profile toggle")
                                        checked: ShellSettings.barUtilShowPerformanceProfileToggle
                                        onToggled: (value) => ShellSettings.setBarUtilShowPerformanceProfileToggle(value)
                                    }
                                    ConfigSwitch {
                                        icon: "videocam"
                                        text: Translation.tr("Record")
                                        checked: ShellSettings.barUtilShowScreenRecord
                                        onToggled: (value) => ShellSettings.setBarUtilShowScreenRecord(value)
                                    }
                                }
                            }

                            // dots BarConfig Workspaces (D-197). Weather is out
                            // of scope in v1 (docs/what/quickshell.md).
                            ConfigSection {
                                icon: "workspaces"
                                title: Translation.tr("Workspaces")

                                ConfigSwitch {
                                    icon: "counter_1"
                                    text: Translation.tr("Always show numbers")
                                    checked: ShellSettings.workspaceAlwaysShowNumbers
                                    onToggled: (value) => ShellSettings.setWorkspaceAlwaysShowNumbers(value)
                                }
                                ConfigSwitch {
                                    icon: "award_star"
                                    text: Translation.tr("Show app icons")
                                    checked: ShellSettings.workspaceShowAppIcons
                                    onToggled: (value) => ShellSettings.setWorkspaceShowAppIcons(value)
                                }
                                ConfigSwitch {
                                    icon: "colors"
                                    text: Translation.tr("Tint app icons")
                                    checked: ShellSettings.workspaceMonochromeIcons
                                    onToggled: (value) => ShellSettings.setWorkspaceMonochromeIcons(value)
                                }

                                ConfigSpinBox {
                                    icon: "view_column"
                                    text: Translation.tr("Workspaces shown")
                                    value: ShellSettings.workspaceShown
                                    from: 1
                                    to: 30
                                    stepSize: 1
                                    onEdited: (value) => ShellSettings.setWorkspaceShown(value)
                                }
                                ConfigSpinBox {
                                    icon: "touch_long"
                                    text: Translation.tr("Number show delay when pressing Super (ms)")
                                    value: ShellSettings.workspaceShowNumberDelay
                                    from: 0
                                    to: 1000
                                    stepSize: 50
                                    onEdited: (value) => ShellSettings.setWorkspaceShowNumberDelay(value)
                                }

                            }

                            // dots BarConfig Tooltips (D-197).
                            ConfigSection {
                                icon: "tooltip"
                                title: Translation.tr("Tooltips")

                                ConfigSwitch {
                                    icon: "ads_click"
                                    text: Translation.tr("Click to show")
                                    tooltip: "Show the bar battery tooltip on click instead of hover"
                                    checked: ShellSettings.barTooltipsClickToShow
                                    onToggled: (value) => ShellSettings.setBarTooltipsClickToShow(value)
                                }
                            }
                        }

                        // ============ Background ============================
                        ColumnLayout {
                            visible: root.pageKey === "background"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            // dots BackgroundConfig.qml — Parallax (D-201)
                            ConfigSection {
                                icon: "sync_alt"
                                title: Translation.tr("Parallax")

                                ConfigSwitch {
                                    icon: "unfold_more_double"
                                    text: Translation.tr("Vertical")
                                    checked: ShellSettings.bgParallaxVertical
                                    onToggled: (value) => ShellSettings.setBgParallaxVertical(value)
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "counter_1"
                                        text: Translation.tr("Depends on workspace")
                                        checked: ShellSettings.bgParallaxEnableWorkspace
                                        onToggled: (value) => ShellSettings.setBgParallaxEnableWorkspace(value)
                                    }
                                    ConfigSwitch {
                                        icon: "side_navigation"
                                        text: Translation.tr("Depends on sidebars")
                                        checked: ShellSettings.bgParallaxEnableSidebar
                                        onToggled: (value) => ShellSettings.setBgParallaxEnableSidebar(value)
                                    }
                                }
                                ConfigSpinBox {
                                    icon: "loupe"
                                    text: Translation.tr("Preferred wallpaper zoom (%)")
                                    value: Math.round(ShellSettings.bgParallaxWorkspaceZoom * 100)
                                    from: 10
                                    to: 200
                                    stepSize: 1
                                    onEdited: (value) => ShellSettings.setBgParallaxWorkspaceZoom(value / 100)
                                }
                            }

                            // dots BackgroundConfig.qml — Widget: Clock (D-201).
                            // AI styling with Gemini is omitted (D-201, D-200).
                            ConfigSection {
                                icon: "clock_loader_40"
                                title: Translation.tr("Widget: Clock")

                                ConfigRow {
                                    Layout.fillWidth: true
                                    ConfigSwitch {
                                        Layout.fillWidth: false
                                        icon: "check"
                                        text: Translation.tr("Enable")
                                        checked: ShellSettings.bgClockEnable
                                        onToggled: (value) => ShellSettings.setBgClockEnable(value)
                                    }
                                    Item { Layout.fillWidth: true }
                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        currentValue: ShellSettings.bgClockPlacementStrategy
                                        onSelected: (value) => ShellSettings.setBgClockPlacementStrategy(String(value))
                                        options: root.bgPlacementOptions
                                    }
                                }
                                ConfigSwitch {
                                    icon: "lock_clock"
                                    text: Translation.tr("Show only when locked")
                                    checked: ShellSettings.bgClockShowOnlyWhenLocked
                                    onToggled: (value) => ShellSettings.setBgClockShowOnlyWhenLocked(value)
                                }
                                ConfigRow {
                                    ConfigSubsection {
                                        visible: !ShellSettings.bgClockShowOnlyWhenLocked
                                        title: Translation.tr("Clock style")
                                        Layout.fillWidth: true
                                        ConfigSelectionArray {
                                            options: root.bgClockStyleOptions
                                            currentValue: ShellSettings.bgClockStyle
                                            onSelected: (value) => ShellSettings.setBgClockStyle(String(value))
                                        }
                                    }
                                    ConfigSubsection {
                                        title: Translation.tr("Clock style (locked)")
                                        Layout.fillWidth: false
                                        ConfigSelectionArray {
                                            options: root.bgClockStyleOptions
                                            currentValue: ShellSettings.bgClockStyleLocked
                                            onSelected: (value) => ShellSettings.setBgClockStyleLocked(String(value))
                                        }
                                    }
                                }

                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "digital")
                                        || ShellSettings.bgClockStyleLocked === "digital"
                                    title: Translation.tr("Digital clock settings")
                                    tooltip: Translation.tr("Font width and roundness settings are only available for some fonts like Google Sans Flex")

                                    ConfigRow {
                                        uniform: true
                                        ConfigSwitch {
                                            icon: "vertical_distribute"
                                            text: Translation.tr("Vertical")
                                            checked: ShellSettings.bgDigitalVertical
                                            onToggled: (value) => ShellSettings.setBgDigitalVertical(value)
                                        }
                                        ConfigSwitch {
                                            icon: "animation"
                                            text: Translation.tr("Animate time change")
                                            checked: ShellSettings.bgDigitalAnimateChange
                                            onToggled: (value) => ShellSettings.setBgDigitalAnimateChange(value)
                                        }
                                    }
                                    ConfigRow {
                                        uniform: true
                                        ConfigSwitch {
                                            icon: "date_range"
                                            text: Translation.tr("Show date")
                                            checked: ShellSettings.bgDigitalShowDate
                                            onToggled: (value) => ShellSettings.setBgDigitalShowDate(value)
                                        }
                                        ConfigSwitch {
                                            icon: "activity_zone"
                                            text: Translation.tr("Use adaptive alignment")
                                            tooltip: Translation.tr("Aligns the date and quote to left, center or right depending on its position on the screen.")
                                            checked: ShellSettings.bgDigitalAdaptiveAlignment
                                            onToggled: (value) => ShellSettings.setBgDigitalAdaptiveAlignment(value)
                                        }
                                    }
                                    FilledTextArea {
                                        Layout.fillWidth: true
                                        placeholderText: Translation.tr("Font family")
                                        text: root.bgFontFamilyDraft
                                        onTextChanged: root.updateBgFontFamily(text)
                                    }
                                    ConfigSlider {
                                        icon: "format_bold"
                                        text: Translation.tr("Font weight")
                                        usePercentTooltip: false
                                        from: 1
                                        to: 1000
                                        value: ShellSettings.bgDigitalFontWeight
                                        onMoved: (value) => ShellSettings.setBgDigitalFontWeight(value)
                                    }
                                    ConfigSlider {
                                        icon: "format_size"
                                        text: Translation.tr("Font size")
                                        usePercentTooltip: false
                                        from: 50
                                        to: 700
                                        value: ShellSettings.bgDigitalFontSize
                                        onMoved: (value) => ShellSettings.setBgDigitalFontSize(value)
                                    }
                                    ConfigSlider {
                                        icon: "fit_width"
                                        text: Translation.tr("Font width")
                                        usePercentTooltip: false
                                        from: 25
                                        to: 125
                                        value: ShellSettings.bgDigitalFontWidth
                                        onMoved: (value) => ShellSettings.setBgDigitalFontWidth(value)
                                    }
                                    ConfigSlider {
                                        icon: "line_curve"
                                        text: Translation.tr("Font roundness")
                                        usePercentTooltip: false
                                        from: 0
                                        to: 100
                                        value: ShellSettings.bgDigitalFontRoundness
                                        onMoved: (value) => ShellSettings.setBgDigitalFontRoundness(value)
                                    }
                                }

                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Cookie clock settings")

                                    ConfigSwitch {
                                        icon: "airwave"
                                        text: Translation.tr("Use old sine wave cookie implementation")
                                        tooltip: Translation.tr("Looks a bit softer and more consistent with different number of sides,\nbut has less impressive morphing")
                                        checked: ShellSettings.bgCookieUseSineCookie
                                        onToggled: (value) => ShellSettings.setBgCookieUseSineCookie(value)
                                    }
                                    ConfigSpinBox {
                                        icon: "add_triangle"
                                        text: Translation.tr("Sides")
                                        value: ShellSettings.bgCookieSides
                                        from: 0
                                        to: 40
                                        stepSize: 1
                                        onEdited: (value) => ShellSettings.setBgCookieSides(value)
                                    }
                                    ConfigSwitch {
                                        icon: "autoplay"
                                        text: Translation.tr("Constantly rotate")
                                        tooltip: Translation.tr("Makes the clock always rotate. This is extremely expensive\n(expect 50% usage on Intel UHD Graphics) and thus impractical.")
                                        checked: ShellSettings.bgCookieConstantlyRotate
                                        onToggled: (value) => ShellSettings.setBgCookieConstantlyRotate(value)
                                    }
                                    ConfigRow {
                                        ConfigSwitch {
                                            enabled: ShellSettings.bgCookieDialNumberStyle === "dots"
                                                || ShellSettings.bgCookieDialNumberStyle === "full"
                                            icon: "brightness_7"
                                            text: Translation.tr("Hour marks")
                                            tooltip: Translation.tr("Can only be turned on using the 'Dots' or 'Full' dial style for aesthetic reasons")
                                            checked: ShellSettings.bgCookieHourMarks
                                            onToggled: (value) => ShellSettings.setBgCookieHourMarks(value)
                                        }
                                        ConfigSwitch {
                                            enabled: ShellSettings.bgCookieDialNumberStyle !== "numbers"
                                            icon: "timer_10"
                                            text: Translation.tr("Digits in the middle")
                                            tooltip: Translation.tr("Can't be turned on when using 'Numbers' dial style for aesthetic reasons")
                                            checked: ShellSettings.bgCookieTimeIndicators
                                            onToggled: (value) => ShellSettings.setBgCookieTimeIndicators(value)
                                        }
                                    }
                                }

                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Dial style")
                                    ConfigSelectionArray {
                                        options: root.bgDialStyleOptions
                                        currentValue: ShellSettings.bgCookieDialNumberStyle
                                        onSelected: (value) => ShellSettings.setBgCookieDialNumberStyle(String(value))
                                    }
                                }
                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Hour hand")
                                    ConfigSelectionArray {
                                        options: root.bgHourHandOptions
                                        currentValue: ShellSettings.bgCookieHourHandStyle
                                        onSelected: (value) => ShellSettings.setBgCookieHourHandStyle(String(value))
                                    }
                                }
                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Minute hand")
                                    ConfigSelectionArray {
                                        options: root.bgMinuteHandOptions
                                        currentValue: ShellSettings.bgCookieMinuteHandStyle
                                        onSelected: (value) => ShellSettings.setBgCookieMinuteHandStyle(String(value))
                                    }
                                }
                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Second hand")
                                    ConfigSelectionArray {
                                        options: root.bgSecondHandOptions
                                        currentValue: ShellSettings.bgCookieSecondHandStyle
                                        onSelected: (value) => ShellSettings.setBgCookieSecondHandStyle(String(value))
                                    }
                                }
                                ConfigSubsection {
                                    visible: (!ShellSettings.bgClockShowOnlyWhenLocked
                                        && ShellSettings.bgClockStyle === "cookie")
                                        || ShellSettings.bgClockStyleLocked === "cookie"
                                    title: Translation.tr("Date style")
                                    ConfigSelectionArray {
                                        options: root.bgDateStyleOptions
                                        currentValue: ShellSettings.bgCookieDateStyle
                                        onSelected: (value) => ShellSettings.setBgCookieDateStyle(String(value))
                                    }
                                }

                                ConfigSubsection {
                                    title: Translation.tr("Quote")
                                    ConfigSwitch {
                                        icon: "check"
                                        text: Translation.tr("Enable")
                                        checked: ShellSettings.bgClockQuoteEnable
                                        onToggled: (value) => ShellSettings.setBgClockQuoteEnable(value)
                                    }
                                    FilledTextArea {
                                        Layout.fillWidth: true
                                        placeholderText: Translation.tr("Quote")
                                        text: root.bgQuoteDraft
                                        onTextChanged: root.updateBgQuote(text)
                                    }
                                }
                            }

                            // dots BackgroundConfig.qml — Widget: Weather (D-201):
                            // only Enable + placement, like dots; the weather
                            // service options live on the Services page
                            // (dots ServicesConfig → Weather).
                            ConfigSection {
                                icon: "weather_mix"
                                title: Translation.tr("Widget: Weather")

                                ConfigRow {
                                    Layout.fillWidth: true
                                    ConfigSwitch {
                                        Layout.fillWidth: false
                                        icon: "check"
                                        text: Translation.tr("Enable")
                                        checked: ShellSettings.bgWeatherEnable
                                        onToggled: (value) => ShellSettings.setBgWeatherEnable(value)
                                    }
                                    Item { Layout.fillWidth: true }
                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        currentValue: ShellSettings.bgWeatherPlacementStrategy
                                        onSelected: (value) => ShellSettings.setBgWeatherPlacementStrategy(String(value))
                                        options: root.bgPlacementOptions
                                    }
                                }
                            }
                        }

                        // ============ Interface =============================
                        // dots InterfaceConfig.qml section order (SETTINGS-2,
                        // D-205), with our extra accessibility/input sections
                        // after them.
                        ColumnLayout {
                            visible: root.pageKey === "interface"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "keyboard"
                                title: "Cheat sheet"

                                ConfigSubsection {
                                    title: "Super key symbol"
                                    tooltip: "You can also manually edit cheatsheetSuperKey"

                                    ConfigSelectionArray {
                                        currentValue: ShellSettings.cheatsheetSuperKey
                                        onSelected: (value) => ShellSettings.setCheatsheetSuperKey(String(value))
                                        options: [
                                            { label: "󰖳", value: "󰖳" }, { label: "", value: "" },
                                            { label: "󰨡", value: "󰨡" }, { label: "", value: "" },
                                            { label: "󰌽", value: "󰌽" }, { label: "󰣇", value: "󰣇" },
                                            { label: "", value: "" }, { label: "", value: "" },
                                            { label: "", value: "" }, { label: "", value: "" },
                                            { label: "", value: "" }, { label: "󱄛", value: "󱄛" },
                                            { label: "", value: "" }, { label: "", value: "" },
                                            { label: "", value: "" }, { label: "⌘", value: "⌘" },
                                            { label: "󰀲", value: "󰀲" }, { label: "󰟍", value: "󰟍" },
                                            { label: "", value: "" }
                                        ]
                                    }
                                }

                                ConfigSwitch {
                                    icon: "keyboard_command_key"
                                    text: "Use macOS-like symbols for mods keys"
                                    tooltip: "e.g. 󰘴 for Ctrl, 󰘵 for Alt, 󰘶 for Shift"
                                    checked: ShellSettings.cheatsheetUseMacSymbol
                                    onToggled: (value) => ShellSettings.setCheatsheetUseMacSymbol(value)
                                }
                                ConfigSwitch {
                                    icon: "keyboard_external_input"
                                    text: "Use symbols for function keys"
                                    tooltip: "e.g. 󱊫 for F1, 󱊶 for F12"
                                    checked: ShellSettings.cheatsheetUseFnSymbol
                                    onToggled: (value) => ShellSettings.setCheatsheetUseFnSymbol(value)
                                }
                                ConfigSwitch {
                                    icon: "mouse"
                                    text: "Use symbols for mouse"
                                    tooltip: "Replace scroll and mouse button names with symbols"
                                    checked: ShellSettings.cheatsheetUseMouseSymbol
                                    onToggled: (value) => ShellSettings.setCheatsheetUseMouseSymbol(value)
                                }
                                ConfigSwitch {
                                    icon: "highlight_keyboard_focus"
                                    text: "Split buttons"
                                    tooltip: "Display modifiers and keys in multiple keycaps"
                                    checked: ShellSettings.cheatsheetSplitButtons
                                    onToggled: (value) => ShellSettings.setCheatsheetSplitButtons(value)
                                }
                                ConfigSpinBox {
                                    icon: "format_size"
                                    text: "Keybind font size"
                                    value: ShellSettings.cheatsheetKeyFontSize
                                    from: 8
                                    to: 30
                                    stepSize: 1
                                    onEdited: (value) => ShellSettings.setCheatsheetKeyFontSize(value)
                                }
                                ConfigSpinBox {
                                    icon: "format_size"
                                    text: "Description font size"
                                    value: ShellSettings.cheatsheetCommentFontSize
                                    from: 8
                                    to: 30
                                    stepSize: 1
                                    onEdited: (value) => ShellSettings.setCheatsheetCommentFontSize(value)
                                }
                            }

                            ConfigSection {
                                icon: "call_to_action"
                                title: "Dock"

                                ConfigSwitch {
                                    icon: "check"
                                    text: "Enable"
                                    checked: ShellSettings.dockEnable
                                    onToggled: (value) => ShellSettings.setDockEnable(value)
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "highlight_mouse_cursor"
                                        text: "Hover to reveal"
                                        checked: ShellSettings.dockHoverToReveal
                                        onToggled: (value) => ShellSettings.setDockHoverToReveal(value)
                                    }
                                    ConfigSwitch {
                                        icon: "keep"
                                        text: "Pinned on startup"
                                        checked: ShellSettings.dockPinnedOnStartup
                                        onToggled: (value) => ShellSettings.setDockPinnedOnStartup(value)
                                    }
                                }
                                ConfigSwitch {
                                    icon: "colors"
                                    text: "Tint app icons"
                                    checked: ShellSettings.dockMonochromeIcons
                                    onToggled: (value) => ShellSettings.setDockMonochromeIcons(value)
                                }
                            }

                            ConfigSection {
                                icon: "lock"
                                title: "Lock screen"

                                ConfigSwitch {
                                    icon: "water_drop"
                                    text: "Use Hyprlock (instead of Quickshell)"
                                    tooltip: "If you want to somehow use fingerprint unlock..."
                                    checked: ShellSettings.lockUseHyprlock
                                    onToggled: (value) => ShellSettings.setLockUseHyprlock(value)
                                }
                                ConfigSwitch {
                                    icon: "account_circle"
                                    text: "Launch on startup"
                                    checked: ShellSettings.lockLaunchOnStartup
                                    onToggled: (value) => ShellSettings.setLockLaunchOnStartup(value)
                                }
                                ConfigSubsection {
                                    title: "Security"
                                    ConfigSwitch {
                                        icon: "settings_power"
                                        text: "Require password to power off/restart"
                                        tooltip: "Remember that on most devices one can always hold the power button to force shutdown"
                                        checked: ShellSettings.lockRequirePasswordToPower
                                        onToggled: (value) => ShellSettings.setLockRequirePasswordToPower(value)
                                    }
                                    ConfigSwitch {
                                        icon: "key_vertical"
                                        text: "Also unlock keyring"
                                        tooltip: "Mostly useful for those who use lock on startup instead of a display manager"
                                        checked: ShellSettings.lockUnlockKeyring
                                        onToggled: (value) => ShellSettings.setLockUnlockKeyring(value)
                                    }
                                }
                                ConfigSubsection {
                                    title: "Style: general"
                                    ConfigSwitch {
                                        icon: "center_focus_weak"
                                        text: "Center clock"
                                        checked: ShellSettings.lockCenterClock
                                        onToggled: (value) => ShellSettings.setLockCenterClock(value)
                                    }
                                    ConfigSwitch {
                                        icon: "info"
                                        text: "Show \"Locked\" text"
                                        checked: ShellSettings.lockShowLockedText
                                        onToggled: (value) => ShellSettings.setLockShowLockedText(value)
                                    }
                                    ConfigSwitch {
                                        icon: "shapes"
                                        text: "Use varying shapes for password characters"
                                        checked: ShellSettings.lockMaterialShapeChars
                                        onToggled: (value) => ShellSettings.setLockMaterialShapeChars(value)
                                    }
                                }
                                ConfigSubsection {
                                    title: "Style: Blurred"
                                    ConfigSwitch {
                                        icon: "blur_on"
                                        text: "Enable blur"
                                        checked: ShellSettings.lockBlurEnable
                                        onToggled: (value) => ShellSettings.setLockBlurEnable(value)
                                    }
                                    ConfigSpinBox {
                                        icon: "loupe"
                                        text: "Extra wallpaper zoom (%)"
                                        value: Math.round(ShellSettings.lockBlurExtraZoom * 100)
                                        from: 1
                                        to: 150
                                        stepSize: 2
                                        onEdited: (value) => ShellSettings.setLockBlurExtraZoom(value / 100)
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "notifications"
                                title: "Notifications"

                                ConfigSpinBox {
                                    icon: "av_timer"
                                    text: "Timeout duration (if not defined by notification) (ms)"
                                    value: ShellSettings.notifTimeout
                                    from: 1000
                                    to: 60000
                                    stepSize: 1000
                                    onEdited: (value) => ShellSettings.setNotifTimeout(value)
                                }
                                ConfigSwitch {
                                    icon: "monitor"
                                    text: "Force specific monitor"
                                    tooltip: "If you have multiple monitors and want notifications to only show on one of them"
                                    checked: ShellSettings.notifForceMonitorEnable
                                    onToggled: (value) => ShellSettings.setNotifForceMonitorEnable(value)
                                }
                                ConfigSubsection {
                                    title: "Monitor"
                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        enabled: ShellSettings.notifForceMonitorEnable
                                        options: root.monitorOptions
                                        currentValue: ShellSettings.notifForceMonitorName
                                        onSelected: (value) => ShellSettings.setNotifForceMonitorName(String(value))
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "select_window"
                                title: "Overlay: General"

                                ConfigSwitch {
                                    icon: "high_density"
                                    text: "Enable opening zoom animation"
                                    checked: ShellSettings.overlayOpeningZoomAnimation
                                    onToggled: (value) => ShellSettings.setOverlayOpeningZoomAnimation(value)
                                }
                                ConfigSwitch {
                                    icon: "texture"
                                    text: "Darken screen"
                                    checked: ShellSettings.overlayDarkenScreen
                                    onToggled: (value) => ShellSettings.setOverlayDarkenScreen(value)
                                }
                            }

                            ConfigSection {
                                icon: "point_scan"
                                title: "Overlay: Crosshair"

                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: "Crosshair code (in Valorant's format)"
                                    text: root.crosshairDraft
                                    onTextChanged: root.updateCrosshair(text)
                                }
                                // dots InterfaceConfig: hint text, flexible
                                // spacer, then the Open editor button (no
                                // wrap — the hint stays on one line).
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.gapMedium

                                    Text {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: "Press Super+G to open the overlay and pin the crosshair"
                                        color: Theme.c.colSubtext
                                        font.family: Tokens.fontMain
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                        textFormat: Text.PlainText
                                        wrapMode: Text.NoWrap
                                    }
                                    Item { Layout.fillWidth: true }
                                    ConfigButton {
                                        icon: "open_in_new"
                                        text: "Open editor"
                                        tooltip: "www.vcrdb.net"
                                        onClicked: Qt.openUrlExternally("https://www.vcrdb.net/builder?c=" + ShellSettings.crosshairCode)
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "point_scan"
                                title: "Overlay: Floating Image"

                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: "Image source"
                                    text: root.floatingImageDraft
                                    onTextChanged: root.updateFloatingImage(text)
                                }
                            }

                            ConfigSection {
                                icon: "screenshot_frame_2"
                                title: "Region selector (screen snipping/Google Lens)"

                                ConfigSubsection {
                                    title: "Hint target regions"
                                    ConfigRow {
                                        ConfigSwitch {
                                            icon: "select_window"
                                            text: "Windows"
                                            checked: ShellSettings.regionTargetWindows
                                            onToggled: (value) => ShellSettings.setRegionTargetWindows(value)
                                        }
                                        ConfigSwitch {
                                            icon: "right_panel_open"
                                            text: "Layers"
                                            checked: ShellSettings.regionTargetLayers
                                            onToggled: (value) => ShellSettings.setRegionTargetLayers(value)
                                        }
                                        ConfigSwitch {
                                            icon: "nearby"
                                            text: "Content"
                                            tooltip: "Could be images or parts of the screen that have some containment. This is done with an image processing algorithm run locally and no AI is used."
                                            checked: ShellSettings.regionTargetContent
                                            onToggled: (value) => ShellSettings.setRegionTargetContent(value)
                                        }
                                    }
                                }
                                ConfigSubsection {
                                    title: "Google Lens"
                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        currentValue: ShellSettings.regionSearchUseCircleSelection ? "circle" : "rectangles"
                                        onSelected: (value) => ShellSettings.setRegionSearchUseCircleSelection(String(value) === "circle")
                                        options: [
                                            { icon: "activity_zone", label: "Rectangular selection", value: "rectangles" },
                                            { icon: "gesture", label: "Circle to Search", value: "circle" }
                                        ]
                                    }
                                }
                                ConfigSubsection {
                                    title: "Rectangular selection"
                                    ConfigSwitch {
                                        icon: "point_scan"
                                        text: "Show aim lines"
                                        checked: ShellSettings.regionShowAimLines
                                        onToggled: (value) => ShellSettings.setRegionShowAimLines(value)
                                    }
                                }
                                ConfigSubsection {
                                    title: "Circle selection"
                                    ConfigSpinBox {
                                        icon: "line_weight"
                                        text: "Stroke width"
                                        value: ShellSettings.regionCircleStrokeWidth
                                        from: 1
                                        to: 20
                                        stepSize: 1
                                        onEdited: (value) => ShellSettings.setRegionCircleStrokeWidth(value)
                                    }
                                    ConfigSpinBox {
                                        icon: "screenshot_frame_2"
                                        text: "Padding"
                                        value: ShellSettings.regionCirclePadding
                                        from: 0
                                        to: 100
                                        stepSize: 5
                                        onEdited: (value) => ShellSettings.setRegionCirclePadding(value)
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "side_navigation"
                                title: "Sidebars"

                                ConfigSwitch {
                                    icon: "memory"
                                    text: "Keep right sidebar loaded"
                                    tooltip: "When enabled keeps the content of the right sidebar loaded to reduce the delay when opening, at the cost of around 15MB of consistent RAM usage"
                                    checked: ShellSettings.sidebarKeepLoaded
                                    onToggled: (value) => ShellSettings.setSidebarKeepLoaded(value)
                                }
                                ConfigSwitch {
                                    icon: "translate"
                                    text: "Enable translator"
                                    checked: ShellSettings.sidebarTranslatorEnable
                                    onToggled: (value) => ShellSettings.setSidebarTranslatorEnable(value)
                                }
                                ConfigSubsection {
                                    title: "Quick toggles"
                                    ConfigSelectionArray {
                                        Layout.fillWidth: false
                                        currentValue: ShellSettings.sidebarQuickTogglesStyle
                                        onSelected: (value) => ShellSettings.setSidebarQuickTogglesStyle(String(value))
                                        options: [
                                            { icon: "password_2", label: "Classic", value: "classic" },
                                            { icon: "action_key", label: "Android", value: "android" }
                                        ]
                                    }
                                    ConfigSpinBox {
                                        enabled: ShellSettings.sidebarQuickTogglesStyle === "android"
                                        icon: "splitscreen_left"
                                        text: "Columns"
                                        value: ShellSettings.sidebarQuickTogglesColumns
                                        from: 1
                                        to: 8
                                        stepSize: 1
                                        onEdited: (value) => ShellSettings.setSidebarQuickTogglesColumns(value)
                                    }
                                }
                                ConfigSubsection {
                                    title: "Sliders"
                                    ConfigSwitch {
                                        icon: "check"
                                        text: "Enable"
                                        checked: ShellSettings.sidebarQuickSlidersEnable
                                        onToggled: (value) => ShellSettings.setSidebarQuickSlidersEnable(value)
                                    }
                                    ConfigSwitch {
                                        icon: "brightness_6"
                                        text: "Brightness"
                                        enabled: ShellSettings.sidebarQuickSlidersEnable
                                        checked: ShellSettings.sidebarQuickSlidersShowBrightness
                                        onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowBrightness(value)
                                    }
                                    ConfigSwitch {
                                        icon: "volume_up"
                                        text: "Volume"
                                        enabled: ShellSettings.sidebarQuickSlidersEnable
                                        checked: ShellSettings.sidebarQuickSlidersShowVolume
                                        onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowVolume(value)
                                    }
                                    ConfigSwitch {
                                        icon: "mic"
                                        text: "Microphone"
                                        enabled: ShellSettings.sidebarQuickSlidersEnable
                                        checked: ShellSettings.sidebarQuickSlidersShowMic
                                        onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowMic(value)
                                    }
                                }
                                ConfigSubsection {
                                    title: "Corner open"
                                    tooltip: "Allows you to open sidebars by clicking or hovering screen corners regardless of bar position"
                                    ConfigSwitch {
                                        icon: "check"
                                        text: "Enable"
                                        checked: ShellSettings.cornerOpenEnable
                                        onToggled: (value) => ShellSettings.setCornerOpenEnable(value)
                                    }
                                    ConfigSwitch {
                                        icon: "highlight_mouse_cursor"
                                        text: "Hover to trigger"
                                        tooltip: "When this is off you'll have to click"
                                        checked: ShellSettings.cornerOpenClickless
                                        onToggled: (value) => ShellSettings.setCornerOpenClickless(value)
                                    }
                                    ConfigRow {
                                        ConfigSwitch {
                                            enabled: !ShellSettings.cornerOpenClickless
                                            text: "Force hover open at absolute corner"
                                            tooltip: "When the previous option is off and this is on, you can still hover the corner's end to open the sidebar, and the remaining area can be used for volume/brightness scroll"
                                            checked: ShellSettings.cornerOpenClicklessCornerEnd
                                            onToggled: (value) => ShellSettings.setCornerOpenClicklessCornerEnd(value)
                                        }
                                        ConfigSpinBox {
                                            icon: "arrow_cool_down"
                                            text: "with vertical offset"
                                            value: ShellSettings.cornerOpenClicklessCornerVerticalOffset
                                            from: 0
                                            to: 20
                                            stepSize: 1
                                            onEdited: (value) => ShellSettings.setCornerOpenClicklessCornerVerticalOffset(value)
                                        }
                                    }
                                    ConfigRow {
                                        uniform: true
                                        ConfigSwitch {
                                            icon: "vertical_align_bottom"
                                            text: "Place at bottom"
                                            checked: ShellSettings.cornerOpenBottom
                                            onToggled: (value) => ShellSettings.setCornerOpenBottom(value)
                                        }
                                        ConfigSwitch {
                                            icon: "unfold_more_double"
                                            text: "Value scroll"
                                            tooltip: "Brightness and volume"
                                            checked: ShellSettings.cornerOpenValueScroll
                                            onToggled: (value) => ShellSettings.setCornerOpenValueScroll(value)
                                        }
                                    }
                                    ConfigSwitch {
                                        icon: "visibility"
                                        text: "Visualize region"
                                        checked: ShellSettings.cornerOpenVisualize
                                        onToggled: (value) => ShellSettings.setCornerOpenVisualize(value)
                                    }
                                    ConfigRow {
                                        ConfigSpinBox {
                                            icon: "arrow_range"
                                            text: "Region width"
                                            value: ShellSettings.cornerOpenRegionWidth
                                            from: 1
                                            to: 300
                                            stepSize: 1
                                            onEdited: (value) => ShellSettings.setCornerOpenRegionWidth(value)
                                        }
                                        ConfigSpinBox {
                                            icon: "height"
                                            text: "Region height"
                                            value: ShellSettings.cornerOpenRegionHeight
                                            from: 1
                                            to: 300
                                            stepSize: 1
                                            onEdited: (value) => ShellSettings.setCornerOpenRegionHeight(value)
                                        }
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "voting_chip"
                                title: "On-screen display"

                                ConfigSpinBox {
                                    icon: "av_timer"
                                    text: "Timeout (ms)"
                                    value: ShellSettings.osdTimeout
                                    from: 100
                                    to: 3000
                                    stepSize: 100
                                    onEdited: (value) => ShellSettings.setOsdTimeout(value)
                                }
                            }

                            ConfigSection {
                                icon: "overview_key"
                                title: "Overview"
                                tooltip: root.overviewTooltip

                                ConfigSwitch {
                                    icon: "check"
                                    text: "Enable"
                                    checked: ShellSettings.overviewEnable
                                    onToggled: (value) => ShellSettings.setOverviewEnable(value)
                                }
                                ConfigSwitch {
                                    icon: "center_focus_strong"
                                    text: "Center icons"
                                    checked: ShellSettings.overviewCenterIcons
                                    onToggled: (value) => ShellSettings.setOverviewCenterIcons(value)
                                }
                                ConfigSpinBox {
                                    icon: "loupe"
                                    text: "Scale (%)"
                                    value: Math.round(ShellSettings.overviewScale * 100)
                                    from: 1
                                    to: 100
                                    stepSize: 1
                                    onEdited: (value) => ShellSettings.setOverviewScale(value / 100)
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSpinBox {
                                        icon: "splitscreen_bottom"
                                        text: "Rows"
                                        value: ShellSettings.overviewRows
                                        from: 1
                                        to: 20
                                        stepSize: 1
                                        onEdited: (value) => ShellSettings.setOverviewRows(value)
                                    }
                                    ConfigSpinBox {
                                        icon: "splitscreen_right"
                                        text: "Columns"
                                        value: ShellSettings.overviewColumns
                                        from: 1
                                        to: 20
                                        stepSize: 1
                                        onEdited: (value) => ShellSettings.setOverviewColumns(value)
                                    }
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSelectionArray {
                                        currentValue: ShellSettings.overviewOrderRightLeft ? 1 : 0
                                        onSelected: (value) => ShellSettings.setOverviewOrderRightLeft(Number(value) === 1)
                                        options: [
                                            { icon: "arrow_forward", label: "Left to right", value: 0 },
                                            { icon: "arrow_back", label: "Right to left", value: 1 }
                                        ]
                                    }
                                    ConfigSelectionArray {
                                        currentValue: ShellSettings.overviewOrderBottomUp ? 1 : 0
                                        onSelected: (value) => ShellSettings.setOverviewOrderBottomUp(Number(value) === 1)
                                        options: [
                                            { icon: "arrow_downward", label: "Top-down", value: 0 },
                                            { icon: "arrow_upward", label: "Bottom-up", value: 1 }
                                        ]
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "wallpaper_slideshow"
                                title: "Wallpaper selector"

                                ConfigSwitch {
                                    icon: "ad"
                                    text: "Use system file picker"
                                    checked: ShellSettings.wallpaperSelectorUseSystemFileDialog
                                    onToggled: (value) => ShellSettings.setWallpaperSelectorUseSystemFileDialog(value)
                                }
                            }

                            ConfigSection {
                                icon: "text_format"
                                title: "Fonts"

                                ConfigSubsection {
                                    title: "Main font"
                                    tooltip: "Used for general UI text"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name (e.g., Google Sans Flex)"
                                        options: root.fontMainOptions
                                        value: ShellSettings.fontMainFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("main", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Numbers font"
                                    tooltip: "Used for displaying numbers"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name"
                                        options: root.fontNumbersOptions
                                        value: ShellSettings.fontNumbersFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("numbers", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Title font"
                                    tooltip: "Used for headings and titles"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name"
                                        options: root.fontTitleOptions
                                        value: ShellSettings.fontTitleFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("title", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Monospace font"
                                    tooltip: "Used for code and terminal"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name (e.g., JetBrains Mono NF)"
                                        options: root.fontMonospaceOptions
                                        value: ShellSettings.fontMonospaceFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("monospace", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Nerd font icons"
                                    tooltip: "Font used for Nerd Font icons"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name (e.g., JetBrains Mono NF)"
                                        options: root.fontIconNerdOptions
                                        value: ShellSettings.fontIconNerdFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("iconNerd", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Reading font"
                                    tooltip: "Used for reading large blocks of text"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name (e.g., Readex Pro)"
                                        options: root.fontReadingOptions
                                        value: ShellSettings.fontReadingFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("reading", String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Expressive font"
                                    tooltip: "Used for decorative/expressive text"
                                    ConfigDropdown {
                                        Layout.fillWidth: true
                                        placeholder: "Font family name (e.g., Space Grotesk)"
                                        options: root.fontExpressiveOptions
                                        value: ShellSettings.fontExpressiveFamily
                                        onSelected: (value) => ShellSettings.setFontFamily("expressive", String(value))
                                    }
                                }
                            }

                        }

                        // ============ Services ==============================
                        // dots ServicesConfig.qml parity (SETTINGS-2, D-212,
                        // D-215): AI, Networking, Resources, Save paths, Search
                        // and Weather in dots order. Music Recognition stays
                        // skipped (no backing service — D-212); the former
                        // default-apps picker and OCR language controls are
                        // config-only since D-212.
                        ColumnLayout {
                            visible: root.pageKey === "services"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            // dots ServicesConfig.qml — AI (D-215): system prompt
                            // (extra models are config-only in settings.json).
                            ConfigSection {
                                icon: "neurology"
                                title: Translation.tr("AI")

                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: Translation.tr("System prompt")
                                    text: root.aiSystemPromptDraft
                                    onTextChanged: root.updateAiSystemPrompt(text)
                                }
                            }

                            // dots ServicesConfig.qml — Networking (D-212).
                            ConfigSection {
                                icon: "cell_tower"
                                title: Translation.tr("Networking")

                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: Translation.tr("User agent (for services that require it)")
                                    text: root.networkingUserAgentDraft
                                    onTextChanged: root.updateNetworkingUserAgent(text)
                                }
                            }

                            // dots ServicesConfig.qml — Resources (D-212).
                            ConfigSection {
                                icon: "memory"
                                title: Translation.tr("Resources")

                                ConfigSpinBox {
                                    icon: "av_timer"
                                    text: Translation.tr("Polling interval (ms)")
                                    value: ShellSettings.resourcesUpdateInterval
                                    from: 100
                                    to: 10000
                                    stepSize: 100
                                    onEdited: (value) => ShellSettings.setResourcesUpdateInterval(value)
                                }
                            }

                            // dots ServicesConfig.qml — Save paths (D-212).
                            ConfigSection {
                                icon: "file_open"
                                title: Translation.tr("Save paths")

                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: Translation.tr("Video Recording Path")
                                    text: root.screenRecordSavePathDraft
                                    onTextChanged: root.updateScreenRecordSavePath(text)
                                }
                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: Translation.tr("Screenshot Path (leave empty to just copy)")
                                    text: root.screenSnipSavePathDraft
                                    onTextChanged: root.updateScreenSnipSavePath(text)
                                }
                            }

                            // dots ServicesConfig.qml — Search (D-212).
                            ConfigSection {
                                icon: "search"
                                title: Translation.tr("Search")

                                ConfigSwitch {
                                    text: Translation.tr("Use Levenshtein distance-based algorithm instead of fuzzy")
                                    tooltip: Translation.tr("Could be better if you make a ton of typos,\nbut results can be weird and might not work with acronyms\n(e.g. \"GIMP\" might not give you the paint program)")
                                    checked: ShellSettings.searchSloppy
                                    onToggled: (value) => ShellSettings.setSearchSloppy(value)
                                }

                                ConfigSubsection {
                                    title: Translation.tr("Prefixes")

                                    ConfigRow {
                                        uniform: true
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Action")
                                            text: root.searchPrefixActionDraft
                                            onTextChanged: root.updateSearchPrefix("action", text)
                                        }
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Clipboard")
                                            text: root.searchPrefixClipboardDraft
                                            onTextChanged: root.updateSearchPrefix("clipboard", text)
                                        }
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Emojis")
                                            text: root.searchPrefixEmojisDraft
                                            onTextChanged: root.updateSearchPrefix("emojis", text)
                                        }
                                    }
                                    ConfigRow {
                                        uniform: true
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Math")
                                            text: root.searchPrefixMathDraft
                                            onTextChanged: root.updateSearchPrefix("math", text)
                                        }
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Shell command")
                                            text: root.searchPrefixShellCommandDraft
                                            onTextChanged: root.updateSearchPrefix("shellCommand", text)
                                        }
                                        FilledTextArea {
                                            Layout.fillWidth: true
                                            placeholderText: Translation.tr("Web search")
                                            text: root.searchPrefixWebSearchDraft
                                            onTextChanged: root.updateSearchPrefix("webSearch", text)
                                        }
                                    }
                                }

                                ConfigSubsection {
                                    title: Translation.tr("Web search")

                                    FilledTextArea {
                                        Layout.fillWidth: true
                                        placeholderText: Translation.tr("Base URL")
                                        text: root.searchEngineBaseUrlDraft
                                        onTextChanged: root.updateSearchEngineBaseUrl(text)
                                    }
                                }
                            }

                            // dots ServicesConfig.qml — Weather (D-201).
                            ConfigSection {
                                icon: "weather_mix"
                                title: Translation.tr("Weather")

                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "assistant_navigation"
                                        text: Translation.tr("Enable GPS based location")
                                        checked: ShellSettings.weatherEnableGPS
                                        onToggled: (value) => ShellSettings.setWeatherEnableGPS(value)
                                    }
                                    ConfigSwitch {
                                        icon: "thermometer"
                                        text: Translation.tr("Fahrenheit unit")
                                        tooltip: Translation.tr("It may take a few seconds to update")
                                        checked: ShellSettings.weatherUseUSCS
                                        onToggled: (value) => ShellSettings.setWeatherUseUSCS(value)
                                    }
                                }
                                FilledTextArea {
                                    Layout.fillWidth: true
                                    placeholderText: Translation.tr("City name")
                                    text: root.weatherCityDraft
                                    onTextChanged: root.updateWeatherCity(text)
                                }
                                ConfigSpinBox {
                                    icon: "av_timer"
                                    text: Translation.tr("Polling interval (m)")
                                    value: ShellSettings.weatherFetchInterval
                                    from: 5
                                    to: 50
                                    stepSize: 5
                                    onEdited: (value) => ShellSettings.setWeatherFetchInterval(value)
                                }
                            }
                        }

                        // ============ Advanced ==============================
                        // dots-hyprland AdvancedConfig parity (D-213): only the
                        // Color generation section, with the same switches and
                        // spin boxes in the same order. State path copy stays on
                        // the Quick page NoticeBox and the rail FAB.
                        ColumnLayout {
                            visible: root.pageKey === "advanced"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "colors"
                                title: Translation.tr("Color generation")

                                ConfigSwitch {
                                    icon: "hardware"
                                    text: Translation.tr("Shell & utilities")
                                    checked: ShellSettings.enableAppsAndShell
                                    onToggled: (value) => ShellSettings.setEnableAppsAndShell(value)
                                }
                                ConfigSwitch {
                                    icon: "tv_options_input_settings"
                                    text: Translation.tr("Qt apps")
                                    checked: ShellSettings.enableQtApps
                                    tooltip: Translation.tr("Shell & utilities theming must also be enabled")
                                    onToggled: (value) => ShellSettings.setEnableQtApps(value)
                                }
                                ConfigSwitch {
                                    icon: "terminal"
                                    text: Translation.tr("Terminal")
                                    checked: ShellSettings.enableTerminal
                                    tooltip: Translation.tr("Shell & utilities theming must also be enabled")
                                    onToggled: (value) => ShellSettings.setEnableTerminal(value)
                                }
                                ConfigRow {
                                    uniform: true
                                    ConfigSwitch {
                                        icon: "dark_mode"
                                        text: Translation.tr("Force dark mode in terminal")
                                        checked: ShellSettings.terminalForceDark
                                        tooltip: Translation.tr("Ignored if terminal theming is not enabled")
                                        onToggled: (value) => ShellSettings.setTerminalForceDark(value)
                                    }
                                }
                                ConfigSpinBox {
                                    icon: "invert_colors"
                                    text: Translation.tr("Terminal: Harmony (%)")
                                    value: Math.round(ShellSettings.terminalHarmony * 100)
                                    from: 0
                                    to: 100
                                    stepSize: 10
                                    onEdited: (value) => ShellSettings.setTerminalHarmony(value / 100)
                                }
                                ConfigSpinBox {
                                    icon: "gradient"
                                    text: Translation.tr("Terminal: Harmonize threshold")
                                    value: Math.round(ShellSettings.terminalHarmonizeThreshold)
                                    from: 0
                                    to: 100
                                    stepSize: 10
                                    onEdited: (value) => ShellSettings.setTerminalHarmonizeThreshold(value)
                                }
                                ConfigSpinBox {
                                    icon: "format_color_text"
                                    text: Translation.tr("Terminal: Foreground boost (%)")
                                    value: Math.round(ShellSettings.terminalFgBoost * 100)
                                    from: 0
                                    to: 100
                                    stepSize: 10
                                    onEdited: (value) => ShellSettings.setTerminalFgBoost(value / 100)
                                }
                            }
                        }

                        // ============ About ==================================
                        ColumnLayout {
                            visible: root.pageKey === "about"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "box"
                                title: "Distro"

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: Tokens.gapMedium
                                    Layout.bottomMargin: Tokens.gapMedium
                                    spacing: 20

                                    BundledIcon {
                                        name: Icons.logoName("distro")
                                        fallback: Icons.distroIcon
                                        size: 80
                                        color: Theme.c.colOnLayer0
                                    }
                                    // dots About: default 5 px column spacing
                                    // under a 22 px title and a 16 px line.
                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: Tokens.gapSmall

                                        Text {
                                            text: "my-arch-linux"
                                            color: Theme.c.colOnLayer0
                                            font.family: Tokens.fontTitle
                                            font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                                            font.weight: Tokens.weightBody
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            text: "Reproducible Arch Linux + Hyprland setup"
                                            color: Theme.c.colSubtext
                                            font.family: Tokens.fontMain
                                            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                                            font.weight: Tokens.weightBody
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "memory"
                                title: "System"

                                InfoRow { label: "Operating system"; value: String(root.about.os || "—") }
                                InfoRow { label: "Kernel"; value: String(root.about.kernel || "—") }
                                InfoRow { label: "Hostname"; value: String(root.about.hostname || "—") }
                                InfoRow {
                                    label: "Hardware"
                                    value: (String(root.about.vendor || "") + " " + String(root.about.product || "")).trim() !== ""
                                        ? (String(root.about.vendor || "") + " " + String(root.about.product || "")).trim()
                                        : "—"
                                }
                                InfoRow { label: "Processor"; value: String(root.about.cpu || "—") }
                                InfoRow { label: "Graphics"; value: String(root.about.graphics || "—") }
                                InfoRow { label: "Memory"; value: String(root.about.memory || "—") }
                            }
                        }

                    }
                }
            }
        }
    }
}

    // --- Inline components ---------------------------------------------------

    // Navigation rail page button (dots NavigationRailButton, D-189, D-193):
    // a 56 px item, 24 px symbol in a 56 x 32 px icon area (filled when
    // toggled), and a 14 px label below the icon when collapsed / beside it
    // when expanded; the sliding highlight pill is drawn behind the button
    // list. Dots settings passes showToggledHighlight:false, so a toggled
    // button has a transparent background (the pill is the only highlight)
    // and no ripple — only non-toggled buttons flash layer-1 active / hover,
    // and the page switches on press (dots onPressed). No tooltip (dots
    // NavigationRailButton has none).
    component RailButton: Item {
        id: railButton

        property string icon: ""
        property string text: ""
        property bool expanded: false
        property bool toggled: false

        readonly property bool hovered: railMouse.containsMouse
        readonly property real baseSize: Tokens.settingsRailButtonSize
        readonly property real highlightHeight: expanded
            ? baseSize : Tokens.settingsRailHighlightHeight

        signal clicked()

        implicitWidth: expanded
            ? baseSize + Tokens.settingsRailLabelExtra + label.implicitWidth
            : baseSize
        implicitHeight: baseSize

        Rectangle {
            id: hoverBackground
            x: 0
            y: (railButton.height - height) / 2
            width: railButton.implicitWidth
            height: railButton.highlightHeight
            radius: Tokens.radiusFull
            color: railButton.toggled
                ? "transparent"
                : (railMouse.pressed ? Theme.c.colLayer1Active
                    : railButton.hovered ? Theme.c.colLayer1Hover : "transparent")
            Behavior on color {
                ColorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.34, 0.80, 0.34, 1.00, 1, 1]
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.42, 1.67, 0.21, 0.90, 1, 1]
                }
            }
        }

        Item {
            id: iconArea
            width: railButton.baseSize
            height: railButton.expanded
                ? Tokens.settingsRailButtonSize : Tokens.settingsRailHighlightHeight
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Icon {
                anchors.centerIn: parent
                name: railButton.icon
                size: Tokens.settingsRailIconSize
                fill: railButton.toggled ? 1 : 0
                weight: (railButton.toggled || railButton.hovered)
                    ? Font.DemiBold : Font.Normal
                color: railButton.toggled
                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer1
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.34, 0.80, 0.34, 1.00, 1, 1]
                    }
                }
            }
        }
        Text {
            id: label
            anchors {
                top: iconArea.bottom
                topMargin: Tokens.gapTiny
                horizontalCenter: iconArea.horizontalCenter
            }
            states: State {
                name: "expanded"
                when: railButton.expanded
                AnchorChanges {
                    target: label
                    anchors {
                        top: undefined
                        horizontalCenter: undefined
                        left: iconArea.right
                        verticalCenter: iconArea.verticalCenter
                    }
                }
            }
            transitions: Transition {
                AnchorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.OutCubic
                }
            }
            text: railButton.text
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.settingsRailLabelSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
        MouseArea {
            id: railMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            // Dots settings switches pages on press (NavigationRailButton
            // onPressed), so the pill starts sliding immediately.
            onPressed: railButton.clicked()
        }
    }

    // Rail expand/collapse button (dots NavigationRailExpandButton, D-193):
    // 40 px circle, menu_open / menu symbol, rotates 180 degrees when
    // collapsed; layer-1 hover / active state and a clipped ripple (dots has
    // no tooltip here).
    component RailExpandButton: Rectangle {
        id: expandButton

        implicitWidth: Tokens.settingsRailExpandSize
        implicitHeight: Tokens.settingsRailExpandSize
        radius: Tokens.radiusFull
        color: expandMouse.pressed ? Theme.c.colLayer1Active
            : (expandMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
        rotation: root.railExpanded ? 0 : -180
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Behavior on rotation {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        Ripple {
            id: expandRipple
            anchors.fill: parent
            radius: expandButton.radius
            color: Theme.c.colLayer1Active
        }
        Icon {
            anchors.centerIn: parent
            name: root.railExpanded ? "menu_open" : "menu"
            size: Tokens.settingsRailIconSize
            color: Theme.c.colOnLayer1
        }
        MouseArea {
            id: expandMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => expandRipple.fire(mouse.x, mouse.y)
            onReleased: expandRipple.release()
            onCanceled: expandRipple.release()
            onClicked: root.railExpanded = !root.railExpanded
        }
    }

    // Config-file FAB (dots FloatingActionButton in settings.qml, D-189,
    // D-193): 56 px, 16 px radius, primaryContainer fill, 26 px edit/check
    // symbol; a 14 px "Config file" / "Path copied" label revealed with the
    // dots Revealer width animation (elementMoveEnter) when the rail is
    // expanded. Left click opens the config file externally, right click
    // copies its path (dots downAction / altAction).
    component RailFab: Rectangle {
        id: fabRoot

        property bool expanded: true
        property bool copied: false

        readonly property bool hovered: fabMouse.containsMouse
        // dots contentRowLayout.horizontalMargins: (baseSize - icon.width)/2
        readonly property real iconMargin:
            (Tokens.settingsFabSize - Tokens.settingsFabIconSize) / 2

        signal clicked()
        signal altClicked()

        implicitWidth: expanded
            ? Math.max(Tokens.settingsFabSize, fabRow.implicitWidth + Tokens.gapMedium * 2)
            : Tokens.settingsFabSize
        implicitHeight: Tokens.settingsFabSize
        radius: Tokens.settingsFabRadius
        color: fabRoot.hovered ? Theme.c.colPrimaryContainerHover
            : Theme.c.colPrimaryContainer
        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.34, 0.80, 0.34, 1.00, 1, 1]
            }
        }

        Ripple {
            id: fabRipple
            anchors.fill: parent
            radius: fabRoot.radius
            color: Theme.c.colPrimaryContainerActive
        }

        Row {
            id: fabRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: fabRoot.iconMargin
            spacing: 0

            Icon {
                id: fabIcon
                anchors.verticalCenter: parent.verticalCenter
                name: fabRoot.copied ? "check" : "edit"
                size: Tokens.settingsFabIconSize
                color: Theme.c.colOnPrimaryContainer
            }
            // dots Revealer: clips the label and animates its width from 0
            // with elementMoveEnter; implicitWidth includes the 5 px spacing
            // and the 15 px trailing margin (dots elementSpacing +
            // horizontalMargins).
            Item {
                id: labelRevealer
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                visible: fabRoot.expanded || implicitWidth > 0
                implicitWidth: fabRoot.expanded
                    ? (fabLabel.implicitWidth + Tokens.gapSmall
                        + fabRoot.iconMargin) : 0
                implicitHeight: fabLabel.implicitHeight
                Behavior on implicitWidth {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEnter)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
                    }
                }

                Text {
                    id: fabLabel
                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.gapSmall
                    anchors.verticalCenter: parent.verticalCenter
                    text: fabRoot.copied ? "Path copied" : "Config file"
                    color: Theme.c.colOnPrimaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.settingsFabLabelSize)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }
        MouseArea {
            id: fabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    fabRoot.altClicked()
                    return
                }
                fabRipple.fire(mouse.x, mouse.y)
            }
            onReleased: (mouse) => {
                if (mouse.button !== Qt.LeftButton)
                    return
                fabRipple.release()
                fabRoot.clicked()
            }
            onCanceled: fabRipple.release()
        }
        StyledToolTip {
            text: "Open the shell config file\nAlternatively right-click to copy path"
            shown: fabRoot.hovered
            placement: "right"
        }
    }

    // Dark/light preference button (dots LightDarkPreferenceButton):
    // 12 px radius layer-2 tile with a 30 px sun/moon symbol and a 12 px
    // label; the active mode is primary with onPrimary content, hover/active
    // state colours and a clipped ripple (D-189, D-193); dots has no tooltip.
    component LightDarkButton: Rectangle {
        id: ldButton

        property bool dark: true
        readonly property bool selected: Theme.isDark === dark
        readonly property bool hovered: ldMouse.containsMouse

        signal clicked()

        implicitWidth: 120
        implicitHeight: 64
        radius: Tokens.radiusSmall
        color: selected
            ? (ldMouse.pressed ? Theme.c.colPrimaryActive
                : ldButton.hovered ? Theme.c.colPrimaryHover : Theme.c.colPrimary)
            : (ldMouse.pressed ? Theme.c.colLayer2Active
                : ldButton.hovered ? Theme.c.colLayer2Hover : Theme.c.colLayer2)
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        Ripple {
            id: ldRipple
            anchors.fill: parent
            radius: ldButton.radius
            color: ldButton.selected ? Theme.c.colPrimaryActive
                : Theme.c.colLayer1Active
        }

        // dots SmallLightDarkPreferenceButton: symbol and 12 px label with
        // spacing 0, centred in the tile.
        Column {
            anchors.centerIn: parent
            spacing: 0

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: ldButton.dark ? "dark_mode" : "light_mode"
                size: Tokens.settingsLightDarkIconSize
                color: ldButton.selected ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ldButton.dark ? "Dark" : "Light"
                color: ldButton.selected ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.settingsLightDarkLabelSize)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
        MouseArea {
            id: ldMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => ldRipple.fire(mouse.x, mouse.y)
            onReleased: ldRipple.release()
            onCanceled: ldRipple.release()
            onClicked: ldButton.clicked()
        }
    }

    component InfoRow: RowLayout {
        id: irow

        property string label: ""
        property string value: ""

        Layout.fillWidth: true
        // D-199: flush left with section headings; keep the 8 px right inset.
        Layout.rightMargin: Tokens.settingsRowPadding
        spacing: Tokens.gapMedium

        Text {
            Layout.preferredWidth: 170
            text: irow.label
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
        Text {
            Layout.fillWidth: true
            text: irow.value
            wrapMode: Text.Wrap
            color: Theme.c.colOnLayer0
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
