import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// In-shell settings UI (SETTINGS-1…5, DESIGN-14, DESIGN-17, D-78, D-81,
// Phase 7, D-134; dots-hyprland structure and styling — Phase 11, D-188,
// D-189). Opened by Super+Comma or the control center; closes on Esc, click
// outside or the close button (SETTINGS-5, SHELL-2). Organised like dots-hyprland
// `settings.qml` into 8 pages (SETTINGS-1, D-188, D-191):
//   Quick        wallpaper preview/choose, dark/light preference buttons,
//                palette scheme, transparency, blur, bar style (D-20, D-170, D-184)
//   General      low/critical battery spin boxes, 24-hour clock, NTP, timezone
//   Bar          bar style, top-left logo icon, Do Not Disturb
//   Background   wallpaper choice/folder, accent colour, palette regeneration
//   Interface    text size/accessibility, touchpad & keyboard, cheatsheet,
//                dock pins (DESIGN-17, D-81, D-76)
//   Services     default apps through xdg-mime, OCR target language
//   Advanced     terminal colour generation, settings state path
//   About        distro logo, OS, kernel, hardware summary (read-only)
// Ctrl+PageUp/PageDown (or Ctrl+Tab) switch pages, as in dots-hyprland. Like
// the dots settings window there is no search field (D-191 removed the
// SETTINGS-1 search to match it; Esc/outside/close dismiss the overlay).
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
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "settings"
    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property real cardWidth: Math.min(Tokens.settingsWidth, root.width - Tokens.gapHuge * 2)
    readonly property real cardHeight: Math.min(Tokens.settingsHeight, root.height - Tokens.gapHuge * 2)

    readonly property var categoryIndex: [
        { key: "quick", title: "Quick", icon: "tune" },
        { key: "general", title: "General", icon: "settings" },
        { key: "bar", title: "Bar", icon: "desktop_windows" },
        { key: "background", title: "Background", icon: "wallpaper" },
        { key: "interface", title: "Interface", icon: "widgets" },
        { key: "services", title: "Services", icon: "apps" },
        { key: "advanced", title: "Advanced", icon: "settings_applications" },
        { key: "about", title: "About", icon: "info" }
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
    property real sensDraft: 0
    property int rateDraft: 40
    property int delayDraft: 300
    property string tzDraft: ""
    property string wallpaperDirDraft: ""
    property string topLeftIconDraft: "distro"
    property string accentDraft: ""
    property int batteryLowDraft: 15
    property int batteryCriticalDraft: 7
    property string ocrLangDraft: "en"

    // System state
    property string timezone: ""
    property bool ntp: false
    property bool tzLoaded: false
    property var about: ({})
    property var mimeDefaults: ({})
    property string pickerFor: ""

    readonly property int selectedRailIndex: {
        var f = categoryIndex
        for (var i = 0; i < f.length; i++) {
            if (f[i].key === selectedKey)
                return i
        }
        return 0
    }

    // Options for the dots ConfigSelectionArray widgets (option tooltips
    // describe the scheme / bar style on hover — D-193).
    readonly property var paletteTooltips: ({
        "auto": "Pick neutral for muted wallpapers or tonal spot for vivid ones",
        "content": "Derive the palette from the wallpaper's colours",
        "expressive": "Playful, high-chroma Material 3 scheme",
        "fidelity": "Stay close to the wallpaper's own colours",
        "fruit-salad": "Bold, colourful scheme with shifted hues",
        "monochrome": "Grayscale scheme with a single accent",
        "neutral": "Low-chroma scheme close to grey",
        "rainbow": "Rotate the hue across the palette",
        "tonal-spot": "Material 3 default tonal-spot scheme"
    })
    readonly property var paletteOptions: {
        var out = []
        var src = ShellSettings.paletteSchemeOptions
        for (var i = 0; i < src.length; i++)
            out.push({
                value: String(src[i].key),
                label: String(src[i].label),
                tooltip: String(root.paletteTooltips[String(src[i].key)] || "")
            })
        return out
    }
    readonly property var barStyleOptions: [
        {
            value: Tokens.barStyleHug, label: "Hug", icon: "line_curve",
            tooltip: "Full-width bar with rounded bottom corners hugging the screen edges"
        },
        {
            value: Tokens.barStyleFloat, label: "Float", icon: "page_header",
            tooltip: "Detached bar with rounded corners and a gap around it"
        },
        {
            value: Tokens.barStylePlain, label: "Plain", icon: "toolbar",
            tooltip: "Full-width square bar with no rounded corners"
        }
    ]

    readonly property var installedApps: {
        var list = DesktopEntries.applications.values.slice()
        list.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return list
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function appId(entry) {
        var id = String(entry.id || "")
        if (id !== "" && id.indexOf(".desktop") !== id.length - 8)
            id += ".desktop"
        return id
    }

    function appNameById(id) {
        if (!id || id === "")
            return "Not set"
        var list = DesktopEntries.applications.values
        for (var i = 0; i < list.length; i++) {
            if (appId(list[i]) === id)
                return String(list[i].name || id)
        }
        return id
    }

    function targetsFor(key) {
        if (key === "web")
            return ["x-scheme-handler/https", "x-scheme-handler/http", "text/html"]
        return ["inode/directory"]
    }

    function currentFor(key) {
        if (key === "web")
            return String(mimeDefaults.https || "")
        return String(mimeDefaults.directory || "")
    }

    function setDarkPreference(dark) {
        ShellState.setDark(!!dark)
    }

    function refreshTz() {
        if (!tzProc.running)
            tzProc.running = true
    }

    function refreshMime() {
        if (!mimeProc.running)
            mimeProc.running = true
    }

    function refreshAbout() {
        if (!aboutProc.running)
            aboutProc.running = true
    }

    function openCategory(key) {
        selectedKey = key
        pickerFor = ""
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

    function setDefaultApp(key, id) {
        if (!id)
            return
        errorText = ""
        var targets = targetsFor(key)
        var cmd = "xdg-mime default " + shellQuote(id)
        for (var i = 0; i < targets.length; i++)
            cmd += " " + targets[i]
        mimeSetProc.command = ["sh", "-c", cmd]
        mimeSetProc.running = true
        pickerFor = ""
    }

    function syncDrafts() {
        sensDraft = ShellSettings.sensitivity
        rateDraft = ShellSettings.repeatRate
        delayDraft = ShellSettings.repeatDelay
        wallpaperDirDraft = ShellSettings.wallpaperDir
        topLeftIconDraft = ShellSettings.topLeftIcon
        accentDraft = ShellSettings.paletteAccent
        batteryLowDraft = ShellSettings.batteryLowThreshold
        batteryCriticalDraft = ShellSettings.batteryCriticalThreshold
        ocrLangDraft = ShellSettings.ocrTargetLang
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

    // --- Shared app picker (default apps and dock pins) ----------------------

    function pickerSelected(entry) {
        var id = appId(entry)
        if (root.pickerFor === "dock")
            return ShellSettings.isPinned(id)
        return root.currentFor(root.pickerFor) === id
    }

    function pickerChoose(entry) {
        var id = appId(entry)
        if (root.pickerFor === "dock")
            ShellSettings.togglePin(id)
        else
            root.setDefaultApp(root.pickerFor, id)
    }

    function pickerTitle() {
        if (root.pickerFor === "dock")
            return "Pin apps to the dock"
        if (root.pickerFor === "web")
            return "Choose the web browser"
        return "Choose the file manager"
    }

    function applyOcrLang() {
        var lang = String(ocrLangDraft || "").trim().toLowerCase()
        errorText = ""
        infoText = ""
        if (!/^[a-z][a-z0-9_+]{0,30}$/.test(lang)) {
            errorText = "Invalid OCR language — use a tesseract language code like en or deu"
            return
        }
        ShellSettings.setOcrTargetLang(lang)
        ocrLangDraft = ShellSettings.ocrTargetLang
        infoText = "OCR language set to " + ShellSettings.ocrTargetLang
    }

    function copySettingsPath() {
        Quickshell.clipboardText = ShellSettings.settingsPath
        errorText = ""
        infoText = "Settings path copied: " + ShellSettings.settingsPath
        copiedPath = true
        copyResetTimer.restart()
    }

    function applyAccent() {
        errorText = ""
        infoText = ""
        if (!ShellSettings.setPaletteAccent(accentDraft)) {
            errorText = "Invalid accent colour — use a hex value like #336699"
            return
        }
        accentDraft = ShellSettings.paletteAccent
        infoText = ShellSettings.paletteAccent === ""
            ? "Accent cleared — palette follows the wallpaper"
            : "Accent " + ShellSettings.paletteAccent + " applied — palette regenerates live"
    }

    function clearAccent() {
        errorText = ""
        infoText = ""
        if (ShellSettings.setPaletteAccent(""))
            infoText = "Accent cleared — palette follows the wallpaper"
        accentDraft = ""
    }

    Component.onCompleted: {
        syncDrafts()
        refreshAbout()
    }

    onIsOpenChanged: {
        if (isOpen) {
            pageSwitchAnim.stop()
            pagePane.opacity = 1
            pageTopMargin = 0
            pageKey = "quick"
            selectedKey = "quick"
            pickerFor = ""
            errorText = ""
            infoText = ""
            copiedPath = false
            tzDraft = timezone
            syncDrafts()
            refreshTz()
            refreshMime()
            refreshAbout()
            // No search field to hold focus (D-191): give it to the card so
            // Ctrl+PageUp/PageDown cycling and Esc work (SHELL-2).
            Qt.callLater(() => settingsCard.forceActiveFocus())
        }
    }

    onSelectedKeyChanged: {
        if (selectedKey === pageKey)
            return
        pageSwitchAnim.restart()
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

    screen: ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    // Deliberate keyboard focus while open for page cycling and Esc (like the
    // launcher; SHELL-2 exception recorded in D-134).
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-settings"

    Timer {
        interval: 5000
        repeat: true
        running: root.isOpen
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
        id: mimeProc
        command: ["sh", "-c",
            "printf 'https=%s\\n' \"$(xdg-mime query default x-scheme-handler/https 2>/dev/null)\"; "
            + "printf 'directory=%s\\n' \"$(xdg-mime query default inode/directory 2>/dev/null)\""]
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
                root.mimeDefaults = map
            }
        }
    }

    Process {
        id: mimeSetProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
            }
        }
        onExited: root.refreshMime()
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
            + "printf 'memory=%s\\n' \"$(awk '/MemTotal/{printf \\\"%.1f GiB\\\", $2/1048576; exit}' /proc/meminfo)\""]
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

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeOverlay()
    }

    Rectangle {
        id: settingsCard
        anchors.centerIn: parent
        width: root.cardWidth
        height: root.cardHeight
        radius: Tokens.radiusWindow
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
        clip: true
        focus: true

        // Page cycling like the dots-hyprland settings window; Esc closes the
        // overlay (SHELL-2) since there is no search field to handle it.
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                ShellState.closeOverlay()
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
                    text: "Settings"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                // Dots window close button: 35 px circle with a 20 px symbol,
                // layer-1 hover/active state, a clipped ripple and a tooltip
                // (D-190, D-193).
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
                        onClicked: ShellState.closeOverlay()
                    }
                    StyledToolTip {
                        text: "Close settings (Esc)"
                        shown: closeMouse.containsMouse
                        placement: "left"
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
                    // Rail tooltips (expand, FAB, collapsed page buttons) sit
                    // to the right of the rail; keep them above the content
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
                                            anchors.fill: parent
                                            visible: ShellSettings.wallpaper !== ""
                                            source: ShellSettings.wallpaper !== ""
                                                ? encodeURI("file://" + ShellSettings.wallpaper) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: false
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
                                            tooltip: "Open the wallpaper selector"
                                            onClicked: ShellState.openOverlay("wallpaper")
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
                                    tooltip: "Let the wallpaper show through panels and overlays"
                                    onToggled: (value) => ShellSettings.setTransparency(value)
                                }
                                ConfigSwitch {
                                    icon: "blur_on"
                                    text: "Blur"
                                    checked: ShellSettings.blur
                                    tooltip: "Blur the wallpaper behind panels and overlays"
                                    onToggled: (value) => ShellSettings.setBlur(value)
                                }
                            }

                            ConfigSection {
                                icon: "screenshot_monitor"
                                title: "Bar & screen"

                                ConfigSubsection {
                                    title: "Bar style"
                                    tooltip: "How the top bar sits against the screen edges"

                                    ConfigSelectionArray {
                                        options: root.barStyleOptions
                                        currentValue: ShellState.barStyle
                                        onSelected: (value) => ShellState.setBarStyle(String(value))
                                    }
                                }
                            }

                            NoticeBox {
                                text: "Not all options are available in this overlay (SETTINGS-1). Shell preferences are stored in " + ShellSettings.settingsPath + "."
                                // dots QuickConfig NoticeBox right-aligns
                                // the Copy path action with a spacer.
                                Item { Layout.fillWidth: true }
                                ConfigButton {
                                    flat: true
                                    icon: root.copiedPath ? "check" : "content_copy"
                                    text: root.copiedPath ? "Path copied" : "Copy path"
                                    tooltip: "Copy the settings file path to the clipboard"
                                    onClicked: root.copySettingsPath()
                                }
                            }
                        }

                        // ============ General ===============================
                        ColumnLayout {
                            visible: root.pageKey === "general"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "battery_android_full"
                                title: "Battery"

                                ConfigRow {
                                    uniform: true

                                    ConfigSpinBox {
                                        icon: "warning"
                                        text: "Low warning"
                                        tooltip: "Show the low battery warning at this percentage"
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
                                        text: "Critical warning"
                                        tooltip: "Show the critical battery alert at this percentage"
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
                            }

                            ConfigSection {
                                icon: "nest_clock_farsight_analog"
                                title: "Time"

                                ConfigSwitch {
                                    icon: "pace"
                                    text: "24-hour clock"
                                    checked: ShellSettings.clock24
                                    tooltip: "Format the bar clock in 24-hour time"
                                    onToggled: (value) => ShellSettings.setClock24(value)
                                }
                                ConfigSwitch {
                                    icon: "schedule"
                                    text: "Network time (NTP)"
                                    checked: root.ntp
                                    tooltip: "Sync the system clock over the network"
                                    onToggled: (value) => root.setNtp(value)
                                }
                                ConfigSubsection {
                                    title: "Time zone"
                                    tooltip: "System timezone — type an IANA name and press Apply"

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
                                            text: "Apply"
                                            tooltip: "Set the timezone with timedatectl"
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

                            ConfigSection {
                                icon: "spoke"
                                title: "Positioning"

                                ConfigSubsection {
                                    title: "Bar style"
                                    tooltip: "How the top bar sits against the screen edges"

                                    ConfigSelectionArray {
                                        options: root.barStyleOptions
                                        currentValue: ShellState.barStyle
                                        onSelected: (value) => ShellState.setBarStyle(String(value))
                                    }
                                }
                                ConfigSubsection {
                                    title: "Top-left icon"
                                    tooltip: "Bar logo: distro, or a bundled logo name such as spark, arch or fedora"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        FilledTextField {
                                            Layout.fillWidth: true
                                            text: root.topLeftIconDraft
                                            placeholder: "distro — or spark, arch, fedora, …"
                                            onEdited: root.topLeftIconDraft = text
                                            onAccepted: ShellSettings.setTopLeftIcon(root.topLeftIconDraft)
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "check"
                                            text: "Apply"
                                            tooltip: "Apply the top-left logo icon"
                                            onClicked: ShellSettings.setTopLeftIcon(root.topLeftIconDraft)
                                        }
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "notifications"
                                title: "Notifications"

                                ConfigSwitch {
                                    icon: "notifications_paused"
                                    text: "Do Not Disturb"
                                    checked: ShellState.dnd
                                    tooltip: "Silence notification popups; notifications still land in history"
                                    onToggled: (value) => ShellState.setDnd(value)
                                }
                            }
                        }

                        // ============ Background ============================
                        ColumnLayout {
                            visible: root.pageKey === "background"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "wallpaper"
                                title: "Wallpaper"

                                ConfigButton {
                                    Layout.fillWidth: true
                                    icon: "wallpaper"
                                    text: ShellSettings.wallpaper !== ""
                                        ? "Choose file — current: " + ShellSettings.wallpaper
                                        : "Choose file"
                                    tooltip: "Open the wallpaper selector"
                                    onClicked: ShellState.openOverlay("wallpaper")
                                }
                                ConfigSubsection {
                                    title: "Wallpaper folder"
                                    tooltip: "Directory the wallpaper selector browses for images"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        FilledTextField {
                                            id: wallpaperDirField
                                            Layout.fillWidth: true
                                            text: root.wallpaperDirDraft
                                            placeholder: "~/Pictures/Wallpapers"
                                            onEdited: root.wallpaperDirDraft = text
                                            onAccepted: ShellSettings.setWallpaperDir(root.wallpaperDirDraft)
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "check"
                                            text: "Apply"
                                            tooltip: "Apply the wallpaper folder"
                                            onClicked: ShellSettings.setWallpaperDir(root.wallpaperDirDraft)
                                        }
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "colors"
                                title: "Color generation"

                                ConfigSubsection {
                                    title: "Accent colour"
                                    tooltip: "Optional #RRGGBB accent override; empty follows the wallpaper"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        FilledTextField {
                                            Layout.fillWidth: true
                                            text: root.accentDraft
                                            placeholder: "#RRGGBB"
                                            onEdited: root.accentDraft = text
                                            onAccepted: root.applyAccent()
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "check"
                                            text: "Apply"
                                            tooltip: "Apply the accent colour and regenerate the palette"
                                            onClicked: root.applyAccent()
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "close"
                                            text: "Clear"
                                            tooltip: "Clear the accent override and follow the wallpaper"
                                            onClicked: root.clearAccent()
                                        }
                                    }
                                }
                                ConfigButton {
                                    Layout.fillWidth: true
                                    icon: "restart_alt"
                                    text: "Regenerate palette"
                                    tooltip: "Regenerate the palette from the current wallpaper"
                                    onClicked: {
                                        ShellSettings.regeneratePalette()
                                        root.errorText = ""
                                        root.infoText = "Regenerating the palette from the wallpaper"
                                    }
                                }
                            }
                        }

                        // ============ Interface =============================
                        ColumnLayout {
                            visible: root.pageKey === "interface"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "accessibility_new"
                                title: "Appearance & accessibility"

                                ConfigSpinBox {
                                    icon: "format_size"
                                    text: "Text size (%)"
                                    tooltip: "Scale shell and accessibility text size"
                                    value: Math.round(ShellSettings.fontScale * 100)
                                    from: 80
                                    to: 160
                                    stepSize: 5
                                    onEdited: (value) => ShellSettings.setFontScale(value / 100)
                                }
                                ConfigSwitch {
                                    icon: "slow_motion_video"
                                    text: "Reduce motion"
                                    checked: ShellSettings.reduceMotion
                                    tooltip: "Use instant transitions instead of animations"
                                    onToggled: (value) => ShellSettings.setReduceMotion(value)
                                }
                                ConfigSwitch {
                                    icon: "contrast"
                                    text: "High contrast"
                                    checked: ShellSettings.highContrast
                                    tooltip: "Boost text and border contrast for accessibility"
                                    onToggled: (value) => ShellSettings.setHighContrast(value)
                                }
                                ConfigSubsection {
                                    title: "Cursor size"
                                    tooltip: "Hyprland cursor size in pixels"

                                    ConfigSelectionArray {
                                        options: [
                                            { value: 24, label: "24", tooltip: "24 px cursor" },
                                            { value: 32, label: "32", tooltip: "32 px cursor" },
                                            { value: 48, label: "48", tooltip: "48 px cursor" }
                                        ]
                                        currentValue: ShellSettings.cursorSize
                                        onSelected: (value) => ShellSettings.setCursorSize(Number(value))
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "touch_app"
                                title: "Touchpad & keyboard"

                                ConfigSwitch {
                                    icon: "touch_app"
                                    text: "Tap to click"
                                    checked: ShellSettings.touchpadTapToClick
                                    tooltip: "Tap the touchpad to click"
                                    onToggled: (value) => ShellSettings.setTouchpadTapToClick(value)
                                }
                                ConfigSwitch {
                                    icon: "swap_vert"
                                    text: "Natural scrolling"
                                    checked: ShellSettings.touchpadNaturalScroll
                                    tooltip: "Scroll content the same direction as the touchpad movement"
                                    onToggled: (value) => ShellSettings.setTouchpadNaturalScroll(value)
                                }
                                ConfigSlider {
                                    icon: "speed"
                                    text: "Pointer sensitivity"
                                    tooltip: "Touchpad pointer speed (−1 … 1)"
                                    from: -1
                                    to: 1
                                    value: root.sensDraft
                                    onMoved: (value) => root.sensDraft = Math.round(value * 100) / 100
                                    onReleased: ShellSettings.setSensitivity(root.sensDraft)
                                }
                                ConfigSpinBox {
                                    icon: "keyboard"
                                    text: "Repeat rate (/s)"
                                    tooltip: "Key repeat rate in keys per second"
                                    value: root.rateDraft
                                    from: 10
                                    to: 100
                                    stepSize: 5
                                    onEdited: (value) => {
                                        root.rateDraft = value
                                        ShellSettings.setRepeatRate(value)
                                    }
                                }
                                ConfigSpinBox {
                                    icon: "timer"
                                    text: "Repeat delay (ms)"
                                    tooltip: "Delay before a held key starts repeating"
                                    value: root.delayDraft
                                    from: 100
                                    to: 1000
                                    stepSize: 50
                                    onEdited: (value) => {
                                        root.delayDraft = value
                                        ShellSettings.setRepeatDelay(value)
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "widgets"
                                title: "Shell"

                                ConfigButton {
                                    Layout.fillWidth: true
                                    icon: "keyboard"
                                    text: "Keybind cheatsheet"
                                    tooltip: "Open the keyboard shortcut cheatsheet"
                                    onClicked: ShellState.openOverlay("cheatsheet")
                                }
                                ConfigButton {
                                    Layout.fillWidth: true
                                    icon: "push_pin"
                                    text: root.pickerFor === "dock"
                                        ? "Close app list" : "Edit dock pins…"
                                    tooltip: "Choose which applications are pinned to the dock"
                                    onClicked: root.pickerFor = root.pickerFor === "dock" ? "" : "dock"
                                }
                            }
                        }

                        // ============ Services ==============================
                        ColumnLayout {
                            visible: root.pageKey === "services"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "apps"
                                title: "Default apps"

                                ConfigSubsection {
                                    title: "Web browser"
                                    tooltip: "Default handler for https/http links and HTML files (xdg-mime)"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            text: root.appNameById(root.currentFor("web"))
                                            elide: Text.ElideRight
                                            color: Theme.c.colOnSecondaryContainer
                                            font.family: Tokens.fontMain
                                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                            font.weight: Tokens.weightBody
                                            textFormat: Text.PlainText
                                        }
                                        ConfigButton {
                                            icon: "web"
                                            text: "Choose…"
                                            tooltip: "Choose the default web browser"
                                            onClicked: root.pickerFor = root.pickerFor === "web" ? "" : "web"
                                        }
                                    }
                                }
                                ConfigSubsection {
                                    title: "File manager"
                                    tooltip: "Default handler for directories (xdg-mime)"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            text: root.appNameById(root.currentFor("dir"))
                                            elide: Text.ElideRight
                                            color: Theme.c.colOnSecondaryContainer
                                            font.family: Tokens.fontMain
                                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                            font.weight: Tokens.weightBody
                                            textFormat: Text.PlainText
                                        }
                                        ConfigButton {
                                            icon: "folder"
                                            text: "Choose…"
                                            tooltip: "Choose the default file manager"
                                            onClicked: root.pickerFor = root.pickerFor === "dir" ? "" : "dir"
                                        }
                                    }
                                }
                            }

                            ConfigSection {
                                icon: "translate"
                                title: "OCR & translation"

                                ConfigSubsection {
                                    title: "Tesseract language"
                                    tooltip: "Tesseract language code used by OCR (e.g. en, deu)"

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsRowSpacing

                                        FilledTextField {
                                            Layout.fillWidth: true
                                            text: root.ocrLangDraft
                                            placeholder: "en"
                                            onEdited: root.ocrLangDraft = text
                                            onAccepted: root.applyOcrLang()
                                        }
                                        ConfigButton {
                                            Layout.fillHeight: true
                                            icon: "check"
                                            text: "Apply"
                                            tooltip: "Apply the OCR language"
                                            onClicked: root.applyOcrLang()
                                        }
                                    }
                                }
                            }
                        }

                        // ============ Advanced ==============================
                        ColumnLayout {
                            visible: root.pageKey === "advanced"
                            Layout.fillWidth: true
                            spacing: Tokens.settingsPageSpacing

                            ConfigSection {
                                icon: "colors"
                                title: "Color generation"

                                ConfigSwitch {
                                    icon: "terminal"
                                    text: "Force dark mode in terminal"
                                    checked: ShellSettings.terminalForceDark
                                    tooltip: "Always generate dark terminal colours, even in the light theme"
                                    onToggled: (value) => ShellSettings.setTerminalForceDark(value)
                                }
                                ConfigSpinBox {
                                    icon: "invert_colors"
                                    text: "Terminal: Harmony (%)"
                                    tooltip: "How strongly terminal ANSI colours harmonise toward the palette primary"
                                    value: Math.round(ShellSettings.terminalHarmony * 100)
                                    from: 0
                                    to: 100
                                    stepSize: 10
                                    onEdited: (value) => ShellSettings.setTerminalHarmony(value / 100)
                                }
                                ConfigSpinBox {
                                    icon: "format_color_text"
                                    text: "Terminal: Foreground boost (%)"
                                    tooltip: "Brightness boost applied to the terminal foreground colour"
                                    value: Math.round(ShellSettings.terminalFgBoost * 100)
                                    from: 0
                                    to: 100
                                    stepSize: 10
                                    onEdited: (value) => ShellSettings.setTerminalFgBoost(value / 100)
                                }
                            }

                            ConfigSection {
                                icon: "file_open"
                                title: "Configuration"

                                ConfigSubsection {
                                    title: "State file"
                                    tooltip: "Shell and Hyprland preferences live in this JSON file"

                                    Text {
                                        Layout.fillWidth: true
                                        text: ShellSettings.settingsPath
                                        wrapMode: Text.Wrap
                                        color: Theme.c.colSubtext
                                        font.family: Tokens.fontMain
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                        font.weight: Tokens.weightBody
                                        textFormat: Text.PlainText
                                    }
                                    ConfigButton {
                                        icon: root.copiedPath ? "check" : "content_copy"
                                        text: root.copiedPath ? "Path copied" : "Copy path"
                                        tooltip: "Copy the settings file path to the clipboard"
                                        onClicked: root.copySettingsPath()
                                    }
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
                                InfoRow { label: "Memory"; value: String(root.about.memory || "—") }
                            }
                        }

                        // Shared app picker for default apps (Services) and dock
                        // pins (Interface), shown below the active page.
                        Rectangle {
                            Layout.fillWidth: true
                            visible: root.pickerFor !== ""
                            implicitHeight: pickerCol.implicitHeight + Tokens.gapMedium * 2
                            radius: Tokens.radiusSmall
                            color: Theme.c.colLayer1
                            border.width: Tokens.borderWidth
                            border.color: Theme.c.colLayer1Border

                            ColumnLayout {
                                id: pickerCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Tokens.gapMedium
                                spacing: Tokens.gapSmall

                                Text {
                                    Layout.fillWidth: true
                                    text: root.pickerTitle()
                                    color: Theme.c.colOnLayer1
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                    font.weight: Tokens.weightTitle
                                    textFormat: Text.PlainText
                                }

                                Flickable {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.min(appColumn.implicitHeight, Tokens.listMaxHeight)
                                    contentWidth: width
                                    contentHeight: appColumn.implicitHeight
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    Column {
                                        id: appColumn
                                        width: parent.width
                                        spacing: Tokens.gapTiny

                                        Repeater {
                                            model: root.pickerFor !== "" ? root.installedApps : []
                                            delegate: MenuRow {
                                                id: appRow
                                                required property var modelData
                                                required property int index

                                                width: appColumn.width
                                                icon: root.pickerSelected(appRow.modelData)
                                                    ? (root.pickerFor === "dock" ? "push_pin" : "radio_button_checked")
                                                    : "apps"
                                                title: String(appRow.modelData.name || "")
                                                subtitle: root.appId(appRow.modelData)
                                                selected: root.pickerSelected(appRow.modelData)
                                                onClicked: root.pickerChoose(appRow.modelData)
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Item { Layout.fillWidth: true }
                                    ShellButton {
                                        compact: true
                                        text: "Close"
                                        onClicked: root.pickerFor = ""
                                    }
                                }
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
    // and the page switches on press (dots onPressed).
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
        StyledToolTip {
            text: railButton.text
            shown: railButton.hovered && !railButton.expanded
            placement: "right"
        }
    }

    // Rail expand/collapse button (dots NavigationRailExpandButton, D-193):
    // 40 px circle, menu_open / menu symbol, rotates 180 degrees when
    // collapsed; layer-1 hover / active state, clipped ripple and a tooltip.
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
        StyledToolTip {
            text: root.railExpanded
                ? "Collapse navigation rail" : "Expand navigation rail"
            shown: expandMouse.containsMouse
            placement: "right"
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

    // Dark/light preference button (dots SmallLightDarkPreferenceButton):
    // 12 px radius layer-2 tile with a 30 px sun/moon symbol and a 12 px
    // label; the active mode is primary with onPrimary content, hover/active
    // state colours, a clipped ripple and a tooltip (D-189, D-193).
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
        StyledToolTip {
            text: ldButton.dark
                ? "Switch to the dark theme" : "Switch to the light theme"
            shown: ldButton.hovered
        }
    }

    component InfoRow: RowLayout {
        id: irow

        property string label: ""
        property string value: ""

        Layout.fillWidth: true
        Layout.leftMargin: Tokens.settingsRowPadding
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
