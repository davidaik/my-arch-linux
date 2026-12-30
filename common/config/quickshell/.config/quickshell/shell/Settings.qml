import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// In-shell settings UI (SETTINGS-1…5, DESIGN-14, DESIGN-17, D-78, D-81,
// Phase 7, D-134). Opened by Super+Comma or the control center; closes on Esc,
// click outside or the close button (SETTINGS-5, SHELL-2). Organised by
// category and searchable (SETTINGS-1):
//   Shell & Hyprland  bar style (hug / float / plain, D-20, D-170), dark/light,
//                     transparency, blur, font scale, DND, wallpaper entry,
//                     keybind cheatsheet (SETTINGS-2)
//   Touchpad & keyboard  tap-to-click, natural scrolling, pointer sensitivity,
//                     keyboard repeat rate/delay (applied through hyprctl eval,
//                     persisted in settings.json — SETTINGS-3/4)
//   Date & time       timezone and NTP through timedatectl, 24-hour clock
//   Default apps      http/https and directory associations through xdg-mime
//                     (D-76)
//   Accessibility     reduce motion, larger text, high contrast, larger cursor
//                     (DESIGN-17, D-81) — live via Theme + session-apply.sh
//   About             hostname, OS, kernel, hardware summary (read-only)
// Shell/Hyprland preferences persist in ~/.config/quickshell-state/settings.json
// (shell.json for the bar style) and apply live without restarting (SETTINGS-3/4).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "settings"
    readonly property string home: String(Quickshell.env("HOME") || "")

    readonly property var categoryIndex: [
        { key: "shell", title: "Shell & Hyprland", icon: "tune",
          terms: "bar style hug float plain floating pill solid full width theme dark light transparency blur font scale wallpaper palette scheme accent terminal harmony boost notification dnd do not disturb cheatsheet" },
        { key: "input", title: "Touchpad & keyboard", icon: "touch_app",
          terms: "touchpad tap to click natural scrolling pointer sensitivity keyboard repeat rate delay" },
        { key: "datetime", title: "Date & time", icon: "schedule",
          terms: "timezone time zone ntp clock 24-hour 12-hour date time" },
        { key: "apps", title: "Default apps", icon: "apps",
          terms: "default apps mime associations browser web file manager directory" },
        { key: "a11y", title: "Accessibility", icon: "accessibility_new",
          terms: "reduce motion animation larger text font scale high contrast cursor" },
        { key: "about", title: "About", icon: "info",
          terms: "about system information hostname kernel hardware cpu memory version" }
    ]

    property string query: ""
    property string selectedKey: "shell"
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
    property real harmonyDraft: 0.6
    property real fgBoostDraft: 0.35

    // System state
    property string timezone: ""
    property bool ntp: false
    property bool tzLoaded: false
    property var about: ({})
    property var mimeDefaults: ({})
    property string pickerFor: ""

    readonly property var filteredCategories: {
        var q = String(query || "").trim().toLowerCase()
        if (q === "")
            return categoryIndex
        var out = []
        for (var i = 0; i < categoryIndex.length; i++) {
            var c = categoryIndex[i]
            if ((String(c.title) + " " + String(c.terms)).toLowerCase().indexOf(q) >= 0)
                out.push(c)
        }
        return out
    }

    readonly property var selectedTitle: {
        for (var i = 0; i < categoryIndex.length; i++) {
            if (categoryIndex[i].key === selectedKey)
                return categoryIndex[i].title
        }
        return ""
    }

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

    function changeFontScale(delta) {
        ShellSettings.setFontScale(ShellSettings.fontScale + delta)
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
        harmonyDraft = ShellSettings.terminalHarmony
        fgBoostDraft = ShellSettings.terminalFgBoost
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
            query = ""
            searchField.text = ""
            selectedKey = "shell"
            pickerFor = ""
            errorText = ""
            infoText = ""
            tzDraft = timezone
            syncDrafts()
            refreshTz()
            refreshMime()
            refreshAbout()
            Qt.callLater(() => searchField.takeFocus())
        }
    }

    onQueryChanged: {
        var f = filteredCategories
        if (f.length === 0)
            return
        var found = false
        for (var i = 0; i < f.length; i++) {
            if (f[i].key === selectedKey)
                found = true
        }
        if (!found)
            selectedKey = f[0].key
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
    // Deliberate keyboard focus while open for the search field (like the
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
        anchors.centerIn: parent
        width: Math.min(Tokens.settingsWidth, parent.width - Tokens.gapHuge * 2)
        height: Math.min(Tokens.settingsHeight, parent.height - Tokens.gapHuge * 2)
        radius: Tokens.radiusLarge
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
        clip: true

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapHuge
            spacing: Tokens.gapLarge

            // --- Header: title, search, close --------------------------------
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: "settings"
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer0
                }
                Text {
                    text: "Settings"
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Item { Layout.fillWidth: true }
                TextField {
                    id: searchField
                    Layout.preferredWidth: Math.min(Tokens.searchWidth, 320)
                    placeholder: "Search settings…"
                    onEdited: root.query = text
                    onEscapePressed: ShellState.closeOverlay()
                    onAccepted: {
                        var f = root.filteredCategories
                        if (f.length > 0)
                            root.openCategory(f[0].key)
                    }
                }
                ShellButton {
                    compact: true
                    icon: "close"
                    onClicked: ShellState.closeOverlay()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.c.colOutlineVariant
            }

            // --- Sidebar + content -------------------------------------------
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.gapLarge

                Column {
                    id: sidebar
                    Layout.preferredWidth: Math.floor(root.width * 0.27)
                    Layout.fillHeight: true
                    spacing: Tokens.gapTiny

                    Text {
                        visible: root.filteredCategories.length === 0
                        text: "No settings match \"" + root.query + "\""
                        wrapMode: Text.Wrap
                        width: parent.width
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }

                    Repeater {
                        model: root.filteredCategories
                        delegate: MenuRow {
                            id: catRow
                            required property var modelData
                            required property int index

                            width: sidebar.width
                            icon: root.selectedKey === catRow.modelData.key
                                ? String(catRow.modelData.icon) : String(catRow.modelData.icon)
                            title: String(catRow.modelData.title)
                            active: root.selectedKey === catRow.modelData.key
                            onClicked: root.openCategory(String(catRow.modelData.key))
                        }
                    }

                    Item { width: 1; height: Tokens.gapMedium }

                    Text {
                        visible: root.errorText !== ""
                        width: parent.width
                        text: root.errorText
                        wrapMode: Text.Wrap
                        color: Theme.c.colError
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: root.infoText !== "" && root.errorText === ""
                        width: parent.width
                        text: root.infoText
                        wrapMode: Text.Wrap
                        color: Theme.c.colSuccess
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.c.colOutlineVariant
                }

                Flickable {
                    id: pane
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: contentColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: contentColumn
                        width: pane.width
                        spacing: Tokens.gapMedium

                        Text {
                            text: root.selectedTitle
                            color: Theme.c.colOnLayer0
                            font.family: Tokens.fontTitle
                            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                            font.weight: Tokens.weightTitle
                            textFormat: Text.PlainText
                        }

                        // ============ Shell & Hyprland ======================
                        ColumnLayout {
                            visible: root.selectedKey === "shell"
                            Layout.fillWidth: true
                            spacing: Tokens.gapMedium

                            SettingRow {
                                label: "Bar style"
                                hint: "Hug (default, rounded bottom corners), float with gaps, or plain rectangle (D-20, D-170)"
                                ShellButton {
                                    compact: true
                                    text: "Hug"
                                    selected: ShellState.barStyle === Tokens.barStyleHug
                                    onClicked: ShellState.setBarStyle(Tokens.barStyleHug)
                                }
                                ShellButton {
                                    compact: true
                                    text: "Float"
                                    selected: ShellState.barStyle === Tokens.barStyleFloat
                                    onClicked: ShellState.setBarStyle(Tokens.barStyleFloat)
                                }
                                ShellButton {
                                    compact: true
                                    text: "Plain"
                                    selected: ShellState.barStyle === Tokens.barStylePlain
                                    onClicked: ShellState.setBarStyle(Tokens.barStylePlain)
                                }
                            }
                            SettingRow {
                                label: "Dark theme"
                                hint: "Switches between the generated dark and light palettes (THEME-3); apps follow live"
                                Switch {
                                    checked: Theme.isDark
                                    onToggled: (value) => ShellState.setDark(value)
                                }
                            }
                            SettingRow {
                                label: "Top-left icon"
                                hint: "Bar logo: distro logo (default) or a bundled logo name — spark, arch, cachyos, fedora, nixos, ubuntu, debian, gentoo, manjaro, endeavouros (D-186)"
                                TextField {
                                    Layout.preferredWidth: 140
                                    text: root.topLeftIconDraft
                                    placeholder: "distro"
                                    onEdited: root.topLeftIconDraft = text
                                    onAccepted: ShellSettings.setTopLeftIcon(root.topLeftIconDraft)
                                }
                                ShellButton {
                                    compact: true
                                    icon: "check"
                                    onClicked: ShellSettings.setTopLeftIcon(root.topLeftIconDraft)
                                }
                            }
                            SettingRow {
                                label: "Transparency"
                                hint: "Translucent surfaces; off makes every layer opaque"
                                Switch {
                                    checked: ShellSettings.transparency
                                    onToggled: (value) => ShellSettings.setTransparency(value)
                                }
                            }
                            SettingRow {
                                label: "Blur"
                                hint: "Hyprland blur behind the bar and panels"
                                Switch {
                                    checked: ShellSettings.blur
                                    onToggled: (value) => ShellSettings.setBlur(value)
                                }
                            }
                            SettingRow {
                                label: "Text size"
                                hint: "Font scale applied live across the shell (DESIGN-17)"
                                ShellButton {
                                    compact: true
                                    icon: "remove"
                                    onClicked: root.changeFontScale(-0.05)
                                }
                                Text {
                                    text: Math.round(ShellSettings.fontScale * 100) + "%"
                                    color: Theme.c.colOnLayer0
                                    font.family: Tokens.fontNumbers
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                                ShellButton {
                                    compact: true
                                    icon: "add"
                                    onClicked: root.changeFontScale(0.05)
                                }
                            }
                            SettingRow {
                                label: "Do Not Disturb"
                                hint: "Notifications stay in history but no popups appear (D-41)"
                                Switch {
                                    checked: ShellState.dnd
                                    onToggled: (value) => ShellState.setDnd(value)
                                }
                            }
                            SettingRow {
                                label: "Wallpaper & palette"
                                hint: ShellSettings.wallpaper !== ""
                                    ? "Current: " + ShellSettings.wallpaper : "No wallpaper chosen yet"
                                ShellButton {
                                    compact: true
                                    icon: "wallpaper"
                                    text: "Choose…"
                                    onClicked: ShellState.openOverlay("wallpaper")
                                }
                            }
                            SettingRow {
                                label: "Palette scheme"
                                hint: "Material colour scheme generated from the wallpaper; Auto picks neutral or tonal spot by image colourfulness (D-184)"
                                Item {
                                    Layout.preferredWidth: 430
                                    implicitHeight: schemeFlow.implicitHeight
                                    Flow {
                                        id: schemeFlow
                                        width: parent.width
                                        spacing: Tokens.gapSmall
                                        Repeater {
                                            model: ShellSettings.paletteSchemeOptions
                                            delegate: ShellButton {
                                                required property var modelData
                                                compact: true
                                                text: String(modelData.label)
                                                selected: ShellSettings.paletteScheme === String(modelData.key)
                                                onClicked: ShellSettings.setPaletteScheme(String(modelData.key))
                                            }
                                        }
                                    }
                                }
                            }
                            SettingRow {
                                label: "Accent colour"
                                hint: ShellSettings.paletteAccent !== ""
                                    ? "Palette source colour: " + ShellSettings.paletteAccent + " (instead of the wallpaper)"
                                    : "Optional #RRGGBB source colour; empty follows the wallpaper (D-184)"
                                TextField {
                                    Layout.preferredWidth: 140
                                    text: root.accentDraft
                                    placeholder: "#RRGGBB"
                                    onEdited: root.accentDraft = text
                                    onAccepted: root.applyAccent()
                                }
                                ShellButton {
                                    compact: true
                                    icon: "check"
                                    text: "Apply"
                                    onClicked: root.applyAccent()
                                }
                                ShellButton {
                                    compact: true
                                    icon: "close"
                                    text: "Clear"
                                    onClicked: root.clearAccent()
                                }
                            }
                            SettingRow {
                                label: "Terminal dark theme"
                                hint: "Keep dark terminal colours in the light theme (foot and OSC sequences, D-184)"
                                Switch {
                                    checked: ShellSettings.terminalForceDark
                                    onToggled: (value) => ShellSettings.setTerminalForceDark(value)
                                }
                            }
                            SettingRow {
                                label: "Terminal harmony"
                                hint: "ANSI hue shift toward the palette accent: " + root.harmonyDraft.toFixed(2)
                                Slider {
                                    Layout.preferredWidth: 180
                                    configuration: Tokens.sliderConfigXS
                                    from: 0
                                    to: 1
                                    value: root.harmonyDraft
                                    onMoved: (v) => root.harmonyDraft = Math.round(v * 100) / 100
                                    onReleased: ShellSettings.setTerminalHarmony(root.harmonyDraft)
                                }
                            }
                            SettingRow {
                                label: "Terminal foreground boost"
                                hint: "Lightness boost keeping ANSI colours distinct from the terminal background: " + root.fgBoostDraft.toFixed(2)
                                Slider {
                                    Layout.preferredWidth: 180
                                    configuration: Tokens.sliderConfigXS
                                    from: 0
                                    to: 1
                                    value: root.fgBoostDraft
                                    onMoved: (v) => root.fgBoostDraft = Math.round(v * 100) / 100
                                    onReleased: ShellSettings.setTerminalFgBoost(root.fgBoostDraft)
                                }
                            }
                            SettingRow {
                                label: "Wallpaper folder"
                                hint: "Directory scanned by the wallpaper selector"
                                TextField {
                                    id: wallpaperDirField
                                    Layout.preferredWidth: 240
                                    text: root.wallpaperDirDraft
                                    placeholder: "~/Pictures/Wallpapers"
                                    onEdited: root.wallpaperDirDraft = text
                                    onAccepted: ShellSettings.setWallpaperDir(root.wallpaperDirDraft)
                                }
                                ShellButton {
                                    compact: true
                                    icon: "check"
                                    onClicked: ShellSettings.setWallpaperDir(root.wallpaperDirDraft)
                                }
                            }
                            SettingRow {
                                label: "Keybind cheatsheet"
                                hint: "Generated from the live Hyprland keybinds (CHEAT-1…3)"
                                ShellButton {
                                    compact: true
                                    icon: "keyboard"
                                    text: "Open"
                                    onClicked: ShellState.openOverlay("cheatsheet")
                                }
                            }
                        }

                        // ============ Touchpad & keyboard ===================
                        ColumnLayout {
                            visible: root.selectedKey === "input"
                            Layout.fillWidth: true
                            spacing: Tokens.gapMedium

                            SettingRow {
                                label: "Tap to click"
                                hint: "Touchpad tap acts as a left click (D-41)"
                                Switch {
                                    checked: ShellSettings.touchpadTapToClick
                                    onToggled: (value) => ShellSettings.setTouchpadTapToClick(value)
                                }
                            }
                            SettingRow {
                                label: "Natural scrolling"
                                hint: "Touchpad content follows the fingers (D-65)"
                                Switch {
                                    checked: ShellSettings.touchpadNaturalScroll
                                    onToggled: (value) => ShellSettings.setTouchpadNaturalScroll(value)
                                }
                            }
                            SettingRow {
                                label: "Pointer sensitivity"
                                hint: "Value: " + root.sensDraft.toFixed(2)
                                Slider {
                                    Layout.preferredWidth: 220
                                    configuration: Tokens.sliderConfigXS
                                    from: -1
                                    to: 1
                                    value: root.sensDraft
                                    onMoved: (v) => root.sensDraft = Math.round(v * 100) / 100
                                    onReleased: ShellSettings.setSensitivity(root.sensDraft)
                                }
                            }
                            SettingRow {
                                label: "Keyboard repeat rate"
                                hint: "Repeats per second: " + root.rateDraft
                                Slider {
                                    Layout.preferredWidth: 220
                                    configuration: Tokens.sliderConfigXS
                                    from: 10
                                    to: 100
                                    value: root.rateDraft
                                    onMoved: (v) => root.rateDraft = Math.round(v)
                                    onReleased: ShellSettings.setRepeatRate(root.rateDraft)
                                }
                            }
                            SettingRow {
                                label: "Keyboard repeat delay"
                                hint: "Milliseconds before repeating: " + root.delayDraft
                                Slider {
                                    Layout.preferredWidth: 220
                                    configuration: Tokens.sliderConfigXS
                                    from: 100
                                    to: 1000
                                    value: root.delayDraft
                                    onMoved: (v) => root.delayDraft = Math.round(v)
                                    onReleased: ShellSettings.setRepeatDelay(root.delayDraft)
                                }
                            }
                        }

                        // ============ Date & time ============================
                        ColumnLayout {
                            visible: root.selectedKey === "datetime"
                            Layout.fillWidth: true
                            spacing: Tokens.gapMedium

                            SettingRow {
                                label: "Timezone"
                                hint: root.timezone !== "" ? "Current: " + root.timezone : "Reading system timezone…"
                                TextField {
                                    id: tzField
                                    Layout.preferredWidth: 220
                                    text: root.tzDraft
                                    placeholder: "Europe/Berlin"
                                    onEdited: root.tzDraft = text
                                    onAccepted: root.applyTimezone()
                                }
                                ShellButton {
                                    compact: true
                                    icon: "check"
                                    text: "Apply"
                                    onClicked: root.applyTimezone()
                                }
                            }
                            SettingRow {
                                label: "Network time (NTP)"
                                hint: root.ntp ? "Automatic clock sync through systemd-timesyncd is on"
                                    : "Automatic clock sync is off"
                                Switch {
                                    checked: root.ntp
                                    onToggled: (value) => root.setNtp(value)
                                }
                            }
                            SettingRow {
                                label: "24-hour clock"
                                hint: "Bar clock format; off shows a 12-hour clock with AM/PM"
                                Switch {
                                    checked: ShellSettings.clock24
                                    onToggled: (value) => ShellSettings.setClock24(value)
                                }
                            }
                        }

                        // ============ Default apps ===========================
                        ColumnLayout {
                            visible: root.selectedKey === "apps"
                            Layout.fillWidth: true
                            spacing: Tokens.gapMedium

                            Text {
                                Layout.fillWidth: true
                                text: "Default associations (D-76): web links and HTML open in the browser, folders in the file manager."
                                wrapMode: Text.Wrap
                                color: Theme.c.colSubtext
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                font.weight: Tokens.weightBody
                                textFormat: Text.PlainText
                            }

                            SettingRow {
                                label: "Web browser"
                                hint: "http / https links and HTML files: " + root.appNameById(root.currentFor("web"))
                                ShellButton {
                                    compact: true
                                    icon: "web"
                                    text: "Choose…"
                                    onClicked: root.pickerFor = root.pickerFor === "web" ? "" : "web"
                                }
                            }
                            SettingRow {
                                label: "File manager"
                                hint: "Folders: " + root.appNameById(root.currentFor("dir"))
                                ShellButton {
                                    compact: true
                                    icon: "folder"
                                    text: "Choose…"
                                    onClicked: root.pickerFor = root.pickerFor === "dir" ? "" : "dir"
                                }
                            }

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
                                        text: root.pickerFor === "web" ? "Choose the web browser" : "Choose the file manager"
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
                                                    icon: root.currentFor(root.pickerFor) === root.appId(modelData)
                                                        ? "radio_button_checked" : "apps"
                                                    title: String(modelData.name || "")
                                                    subtitle: root.appId(modelData)
                                                    selected: root.currentFor(root.pickerFor) === root.appId(modelData)
                                                    onClicked: root.setDefaultApp(root.pickerFor, root.appId(modelData))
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

                        // ============ Accessibility ==========================
                        ColumnLayout {
                            visible: root.selectedKey === "a11y"
                            Layout.fillWidth: true
                            spacing: Tokens.gapMedium

                            SettingRow {
                                label: "Reduce motion"
                                hint: "Disables Hyprland animations and shell motion (DESIGN-17)"
                                Switch {
                                    checked: ShellSettings.reduceMotion
                                    onToggled: (value) => ShellSettings.setReduceMotion(value)
                                }
                            }
                            SettingRow {
                                label: "Larger text"
                                hint: "Font scale " + Math.round(ShellSettings.fontScale * 100) + "% — live in the shell and apps"
                                ShellButton {
                                    compact: true
                                    icon: "remove"
                                    onClicked: root.changeFontScale(-0.05)
                                }
                                ShellButton {
                                    compact: true
                                    icon: "add"
                                    onClicked: root.changeFontScale(0.05)
                                }
                            }
                            SettingRow {
                                label: "High contrast"
                                hint: "Stronger content colours and borders (DESIGN-17)"
                                Switch {
                                    checked: ShellSettings.highContrast
                                    onToggled: (value) => ShellSettings.setHighContrast(value)
                                }
                            }
                            SettingRow {
                                label: "Cursor size"
                                hint: "Larger pointer cursor (DESIGN-17)"
                                Repeater {
                                    model: [24, 32, 48]
                                    delegate: ShellButton {
                                        id: cursorChip
                                        required property var modelData
                                        required property int index
                                        compact: true
                                        text: String(cursorChip.modelData)
                                        selected: ShellSettings.cursorSize === Number(cursorChip.modelData)
                                        onClicked: ShellSettings.setCursorSize(Number(cursorChip.modelData))
                                    }
                                }
                            }
                        }

                        // ============ About ==================================
                        ColumnLayout {
                            visible: root.selectedKey === "about"
                            Layout.fillWidth: true
                            spacing: Tokens.gapSmall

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
                }
            }
        }
    }

    // --- Inline components ---------------------------------------------------

    component SettingRow: RowLayout {
        id: srow

        property string label: ""
        property string hint: ""
        default property alias controls: ctrl.data

        Layout.fillWidth: true
        spacing: Tokens.gapMedium

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapTiny

            Text {
                Layout.fillWidth: true
                visible: srow.label !== ""
                text: srow.label
                color: Theme.c.colOnLayer0
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightTitle
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                visible: srow.hint !== ""
                text: srow.hint
                wrapMode: Text.Wrap
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            id: ctrl
            spacing: Tokens.gapSmall
        }
    }

    component InfoRow: RowLayout {
        id: irow

        property string label: ""
        property string value: ""

        Layout.fillWidth: true
        spacing: Tokens.gapMedium

        Text {
            Layout.preferredWidth: 170
            text: irow.label
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
        Text {
            Layout.fillWidth: true
            text: irow.value
            wrapMode: Text.Wrap
            color: Theme.c.colOnLayer0
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
