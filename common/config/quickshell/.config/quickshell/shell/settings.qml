//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
//
// Settings window (SETTINGS-1…6, DESIGN-14, DESIGN-17) in Material 3 Expressive
// (D-316). A real Hyprland window (D-202), started as its own Quickshell
// instance with `qs -p ~/.config/quickshell/shell/settings.qml` from
// Super+Comma (keybinds.lua) and the control center, and floated or tiled by the
// "settings-window" rule (settingsWindowMode, D-323). Closing it quits the process.
//
// Twelve pages: Quick, General, Display (DisplayPage.qml, D-327), Connectivity
// (ConnectionsPage.qml, D-341), Power (PowerPage.qml, D-342), Bar, Background,
// Lock Screen (D-336), Interface, Services, Advanced and About. SETTINGS_PAGE=<key> in the environment
// selects the first one shown. A page is a SettingsPage with SettingsGroups of Settings*Row
// items; Interface uses collapsible groups. Rows register nothing: the search
// (Ctrl+F) filters them by their own title, description and choices, and shows
// the matching rows of all pages as working controls.
//
// Keys: Ctrl+F search, Esc clears the search and then closes,
// Ctrl+PageUp/PageDown or Ctrl+Tab switch pages.
//
// Choices persist in ~/.config/quickshell-state/ through ShellSettings and
// ShellState, and apply live (SETTINGS-3/4). Some settings are only in
// settings.json: topLeftIcon, accent colour, wallpaper folder, OCR language
// and default apps (D-186, D-201, D-212).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

ApplicationWindow {
    id: root

    visible: true
    onClosing: Qt.quit()
    title: "my-arch-linux Settings"
    minimumWidth: 750
    minimumHeight: 500
    width: Tokens.settingsWidth
    height: Tokens.settingsHeight
    color: Theme.c.colSettingsWindow

    // `sides` is the shape behind the icon in the page title. The icons are the
    // dots-hyprland ones, `iconRotation` included (D-326).
    readonly property var categoryIndex: [
        { key: "quick", title: Translation.tr("Quick"), icon: "instant_mix", sides: 9 },
        { key: "general", title: Translation.tr("General"), icon: "browse", sides: 8 },
        { key: "display", title: Translation.tr("Display"), icon: "monitor", sides: 4 },
        { key: "connections", title: Translation.tr("Connections"), icon: "wifi", sides: 6 },
        { key: "power", title: Translation.tr("Power"), icon: "bolt", sides: 8 },
        { key: "bar", title: Translation.tr("Bar"), icon: "toast", iconRotation: 180, sides: 4 },
        { key: "background", title: Translation.tr("Background"), icon: "texture", sides: 12 },
        { key: "lock", title: Translation.tr("Lock Screen"), icon: "lock", sides: 7 },
        { key: "interface", title: Translation.tr("Interface"), icon: "bottom_app_bar", sides: 6 },
        { key: "services", title: Translation.tr("Services"), icon: "settings", sides: 5 },
        { key: "advanced", title: Translation.tr("Advanced"), icon: "construction", sides: 7 },
        { key: "about", title: Translation.tr("About"), icon: "info", sides: 10 }
    ]
    readonly property var pages: [quickPage, generalPage, displayPage, connectionsPage,
        powerPage, barPage, backgroundPage, lockPage, interfacePage, servicesPage, advancedPage, aboutPage]

    readonly property string startKey: {
        var key = String(Quickshell.env("SETTINGS_PAGE") || "")
        return categoryIndex.some(c => c.key === key) ? key : "quick"
    }
    property string selectedKey: startKey
    // Page on screen: follows selectedKey halfway through the page transition.
    property string pageKey: startKey
    property real pageTopMargin: 0
    property bool railExpanded: true
    property bool copiedPath: false

    readonly property string query: searchField.text.trim().toLowerCase()
    readonly property bool searching: query !== ""
    readonly property int matchTotal: pages.reduce((sum, page) => sum + page.matchCount, 0)
    readonly property var currentCategory: categoryIndex.find(c => c.key === pageKey)

    property string timezone: ""
    property string tzDraft: ""
    property bool ntp: false
    property var about: ({})
    property var monitorNames: []
    // Installed font families (D-208), from `fc-list : family`.
    property var fontFamilies: []
    // Read from `hyprctl binds -j` (D-210), so the hint follows the keybind.
    property string overviewShortcut: ""
    readonly property string overviewHint: overviewShortcut !== ""
        ? Translation.tr("Opens with") + " " + overviewShortcut
        : Translation.tr("Opens with a right-click on a workspace in the bar")

    readonly property var barPositionOptions: [
        { value: Tokens.barPositionTop, label: Translation.tr("Top"), icon: "arrow_upward" },
        { value: Tokens.barPositionLeft, label: Translation.tr("Left"), icon: "arrow_back" },
        { value: Tokens.barPositionBottom, label: Translation.tr("Bottom"), icon: "arrow_downward" },
        { value: Tokens.barPositionRight, label: Translation.tr("Right"), icon: "arrow_forward" }
    ]
    readonly property var barStyleOptions: [
        { value: Tokens.barStylePlain, label: Translation.tr("Rect"), icon: "toolbar" },
        { value: Tokens.barStyleHug, label: Translation.tr("Hug"), icon: "line_curve" },
        { value: Tokens.barStyleFloat, label: Translation.tr("Float"), icon: "page_header" },
        { value: Tokens.barStyleIslands, label: Translation.tr("Islands"), icon: "page_control" }
    ]
    readonly property var timeFormatOptions: [
        { value: "hh:mm", label: "24h" },
        { value: "h:mm ap", label: "12h am/pm" },
        { value: "h:mm AP", label: "12h AM/PM" }
    ]
    readonly property var bgPlacementOptions: [
        { value: "free", label: Translation.tr("Draggable"), icon: "drag_pan" },
        { value: "leastBusy", label: Translation.tr("Least busy"), icon: "category" },
        { value: "mostBusy", label: Translation.tr("Most busy"), icon: "shapes" }
    ]
    readonly property var bgClockStyleOptions: [
        { value: "digital", label: Translation.tr("Digital"), icon: "timer_10" },
        { value: "cookie", label: Translation.tr("Cookie"), icon: "cookie" }
    ]
    readonly property var lockDesignOptions: [
        { value: "horizon", label: Translation.tr("Horizon") },
        { value: "cookie", label: Translation.tr("Cookie window") }
    ]
    readonly property var lockSourceOptions: [
        { value: "screenshot", label: Translation.tr("Desktop"), icon: "desktop_windows" },
        { value: "wallpaper", label: Translation.tr("Wallpaper"), icon: "wallpaper" },
        { value: "image", label: Translation.tr("Image"), icon: "image" },
        { value: "color", label: Translation.tr("Color"), icon: "palette" }
    ]
    readonly property var monitorOptions: monitorNames.map(
        name => ({ value: String(name), label: displayPage.shortName(String(name)) }))
    readonly property var languageOptions: {
        var codes = Translation.availableLanguages.map(String)
        var current = ShellSettings.uiLanguage
        if (current !== "auto" && codes.indexOf(current) < 0)
            codes.push(current)
        return [{ value: "auto", label: Translation.tr("Auto (System)") }].concat(
            codes.map(code => ({ value: code, label: code })))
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

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function applyTimezone() {
        var tz = tzDraft.trim()
        if (tz === "")
            return
        if (!/^[A-Za-z0-9_+\-]+(\/[A-Za-z0-9_+\-]+)*$/.test(tz)) {
            showMessage(Translation.tr("Invalid time zone. Use a name like Europe/Berlin"), true)
            return
        }
        tzSetProc.command = ["sh", "-c", "timedatectl set-timezone " + shellQuote(tz)]
        tzSetProc.running = true
    }

    function setNtp(value) {
        ntpProc.command = ["sh", "-c", "timedatectl set-ntp " + (value ? "true" : "false")]
        ntpProc.running = true
    }

    function refreshSystem() {
        tzProc.running = true
        monitorsProc.running = true
        bindsProc.running = true
    }

    // Window mode setting (D-323): switch the open window right away, like
    // files.qml (D-303). How the next one opens is the "settings-window" rule.
    // Floating restores the default size and centres the window, because
    // Hyprland floats a tiled window around its tile. Found by process, because
    // Super+Comma can open a second window with the same title.
    function applyWindowMode() {
        var lua = ShellSettings.settingsWindowMode === "tiling"
            ? "hl.dispatch(hl.dsp.window.float({ action = \"disable\", window = w }))"
            : "if not w.floating then " +
              "hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = w })); " +
              "hl.dispatch(hl.dsp.window.resize({ x = " + Tokens.settingsWidth +
              ", y = " + Tokens.settingsHeight + ", window = w })); " +
              "hl.dispatch(hl.dsp.window.center({ window = w })) end"
        Hyprland.dispatch("function() local w = hl.get_window(\"pid:" + Quickshell.processId + "\"); " +
            "if w then " + lua + " end; end")
    }

    Connections {
        target: ShellSettings
        function onSettingsWindowModeChanged() { root.applyWindowMode() }
    }

    // --- Navigation and search ----------------------------------------------

    function openCategory(key) {
        clearSearch()
        selectedKey = key
    }

    function cycleCategory(delta) {
        var i = categoryIndex.findIndex(c => c.key === selectedKey)
        openCategory(categoryIndex[(i + delta + categoryIndex.length) % categoryIndex.length].key)
    }

    // From a search result to the group on its page.
    function openGroup(key, group) {
        group.open = true
        pageKey = key
        selectedKey = key
        clearSearch()
        revealTimer.group = group
        revealTimer.restart()
    }

    function clearSearch() {
        searchField.text = ""
        settingsCard.forceActiveFocus()
    }

    function showPage() {
        pageKey = selectedKey
        pageFlick.jumpTo(0)
    }

    function showMessage(text, isError) {
        snackbar.text = text
        snackbar.isError = isError
        snackbarTimer.interval = isError ? 7000 : 2500
        snackbarTimer.restart()
    }

    function copySettingsPath() {
        Quickshell.clipboardText = ShellSettings.settingsPath
        copiedPath = true
        showMessage(Translation.tr("Path copied:") + " " + ShellSettings.settingsPath, false)
    }

    Component.onCompleted: {
        refreshSystem()
        fontsProc.running = true
        aboutProc.running = true
        Qt.callLater(() => settingsCard.forceActiveFocus())
    }

    onSelectedKeyChanged: {
        if (selectedKey !== pageKey)
            pageSwitchAnim.restart()
    }
    onSearchingChanged: pageFlick.jumpTo(0)
    onActiveChanged: if (active) refreshSystem()

    SequentialAnimation {
        id: pageSwitchAnim

        NumberAnimation {
            target: pageColumn
            property: "opacity"
            from: 1
            to: 0
            duration: Theme.motion(Tokens.settingsPageSwitchExit)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedFirstHalf
        }
        ScriptAction {
            script: root.showPage()
        }
        ScriptAction {
            script: root.pageTopMargin = Tokens.settingsPageSwitchSlide
        }
        ParallelAnimation {
            NumberAnimation {
                target: pageColumn
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.motion(Tokens.settingsPageSwitchEnter)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedLastHalf
            }
            NumberAnimation {
                target: root
                property: "pageTopMargin"
                to: 0
                duration: Theme.motion(Tokens.settingsPageSwitchEnter)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedLastHalf
            }
        }
    }

    Timer {
        id: revealTimer
        property var group: null
        // The page is laid out on the next frames, and an opening group grows.
        interval: 60
        onTriggered: pageFlick.contentY = Math.max(0, Math.min(
            group.mapToItem(pageColumn, 0, 0).y - Tokens.settingsColumnMargin,
            pageFlick.contentHeight - pageFlick.height))
    }

    Timer {
        id: snackbarTimer
        onTriggered: root.copiedPath = false
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: tzProc.running = true
    }

    function chooseLockImage() {
        imagePicker.choose(ShellSettings.lockLook.image, (path) => {
            ShellSettings.setLockLook("image", path)
            ShellSettings.setLockLook("source", "image")
        })
    }

    Shortcut {
        enabled: !imagePicker.show && !confirmDialog.show
        sequences: [StandardKey.Find]
        onActivated: {
            searchField.forceActiveFocus()
            searchField.selectAll()
        }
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
                        if (root.tzDraft === "")
                            root.tzDraft = root.timezone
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
                    root.showMessage(msg, true)
                else
                    root.showMessage(Translation.tr("Time zone applied"), false)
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
                    root.showMessage(msg, true)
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
        focus: true

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.searching)
                    root.clearSearch()
                else
                    root.close()
                event.accepted = true
            } else if (event.modifiers & Qt.ControlModifier) {
                var next = event.key === Qt.Key_PageDown || event.key === Qt.Key_Tab
                var previous = event.key === Qt.Key_PageUp || event.key === Qt.Key_Backtab
                if (next || previous) {
                    root.cycleCategory(next ? 1 : -1)
                    event.accepted = true
                }
            }
        }

        // A press outside the focused text field ends typing (D-346). Lies
        // above the content, because the page's Flickable keeps presses from
        // anything below it, and passes every press on.
        MouseArea {
            anchors.fill: parent
            z: 1
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: (mouse) => {
                var field = root.activeFocusItem
                if (field && field.cursorPosition !== undefined
                        && !field.contains(mapToItem(field, mouse.x, mouse.y)))
                    settingsCard.forceActiveFocus()
                mouse.accepted = false
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.settingsPadding
            spacing: Tokens.settingsPadding

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.settingsHeaderHeight
                spacing: 12

                MorphButton {
                    Layout.leftMargin: 12
                    implicitWidth: Tokens.settingsActionHeight
                    implicitHeight: Tokens.settingsActionHeight
                    color: "transparent"
                    contentColor: Theme.c.colOnSurface
                    onClicked: root.railExpanded = !root.railExpanded

                    Icon {
                        anchors.centerIn: parent
                        name: root.railExpanded ? "menu_open" : "menu"
                        size: Tokens.settingsItemIconSize
                        color: Theme.c.colOnSurface
                    }
                }
                StyledText {
                    id: titleText
                    text: Translation.tr("Settings")
                    color: Theme.c.colOnSurface
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    id: searchPill
                    Layout.fillWidth: true
                    Layout.maximumWidth: Tokens.settingsSearchWidth
                    Layout.preferredWidth: Tokens.settingsSearchWidth
                    implicitHeight: Tokens.settingsActionHeight
                    radius: height / 2
                    color: Theme.c.colSettingsRow
                    border.width: searchField.activeFocus ? 2 : 0
                    border.color: Theme.c.colPrimary

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: searchField.forceActiveFocus()
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: searchField.text !== "" ? 6 : 12
                        spacing: 12

                        Icon {
                            name: "search"
                            size: Tokens.settingsItemIconSize
                            color: Theme.c.colOnSurfaceVariant
                        }
                        Basic.TextField {
                            id: searchField
                            Layout.fillWidth: true
                            padding: 0
                            background: null
                            placeholderText: Translation.tr("Search settings")
                            placeholderTextColor: Theme.c.colOnSurfaceVariant
                            color: Theme.c.colOnSurface
                            selectionColor: Theme.c.colPrimary
                            selectedTextColor: Theme.c.colOnPrimary
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                        }
                        Rectangle {
                            visible: searchField.text === ""
                            implicitWidth: hintText.implicitWidth + 20
                            implicitHeight: 28
                            radius: 10
                            color: Theme.c.colSettingsField

                            StyledText {
                                id: hintText
                                anchors.centerIn: parent
                                text: "Ctrl + F"
                                color: Theme.c.colOnSurfaceVariant
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            }
                        }
                        MorphButton {
                            visible: searchField.text !== ""
                            implicitWidth: 36
                            implicitHeight: 36
                            color: Theme.c.colSettingsField
                            contentColor: Theme.c.colOnSurface
                            onClicked: root.clearSearch()

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                color: Theme.c.colOnSurface
                            }
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                MorphButton {
                    id: closeButton
                    Layout.rightMargin: 4
                    implicitWidth: Tokens.settingsActionHeight
                    implicitHeight: Tokens.settingsActionHeight
                    color: Theme.c.colSettingsRow
                    contentColor: Theme.c.colOnSurface
                    onClicked: root.close()

                    Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: Tokens.settingsItemIconSize
                        color: Theme.c.colOnSurface
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.settingsPadding

                ColumnLayout {
                    id: rail
                    Layout.fillHeight: true
                    Layout.fillWidth: false
                    Layout.preferredWidth: root.railExpanded
                        ? Tokens.settingsNavWidth : Tokens.settingsNavCompactWidth
                    spacing: 4

                    // Scrolls when the window is too low for all pages.
                    StyledFlickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: navColumn.implicitHeight
                        interactive: contentHeight > height
                        clip: true

                        Column {
                            id: navColumn
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: root.categoryIndex

                                delegate: SettingsNavItem {
                                    required property var modelData
                                    required property int index

                                    width: navColumn.width
                                    icon: modelData.icon
                                    iconRotation: modelData.iconRotation ?? 0
                                    text: modelData.title
                                    expanded: root.railExpanded
                                    selected: !root.searching && root.selectedKey === modelData.key
                                    matches: root.searching ? root.pages[index].matchCount : -1
                                    onClicked: root.openCategory(modelData.key)
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: root.railExpanded
                        Layout.bottomMargin: 4
                        spacing: Tokens.controlConnectedGap

                        MorphButton {
                            visible: root.railExpanded
                            Layout.fillWidth: true
                            implicitHeight: Tokens.settingsActionHeight
                            rightRadius: Tokens.settingsControlInnerRadius
                            color: Theme.c.colSecondaryContainer
                            contentColor: Theme.c.colOnSecondaryContainer
                            onClicked: Qt.openUrlExternally(ShellSettings.settingsPath)

                            Row {
                                anchors.centerIn: parent
                                spacing: 8

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "edit_document"
                                    color: Theme.c.colOnSecondaryContainer
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Translation.tr("Config file")
                                    color: Theme.c.colOnSecondaryContainer
                                    font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
                                }
                            }
                        }
                        MorphButton {
                            id: copyButton
                            implicitWidth: Tokens.settingsActionHeight
                            implicitHeight: Tokens.settingsActionHeight
                            leftRadius: root.railExpanded
                                ? Tokens.settingsControlInnerRadius : height / 2
                            rightRadius: height / 2
                            color: Theme.c.colSecondaryContainer
                            contentColor: Theme.c.colOnSecondaryContainer
                            onClicked: root.copySettingsPath()

                            Icon {
                                anchors.centerIn: parent
                                name: root.copiedPath ? "check" : "content_copy"
                                color: Theme.c.colOnSecondaryContainer
                            }
                            StyledToolTip {
                                extraVisibleCondition: copyButton.hovered
                                text: Translation.tr("Copy path")
                                placement: "right"
                            }
                        }
                    }
                }

                Rectangle {
                    id: contentCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Tokens.settingsContentRadius
                    color: Theme.c.colSettingsCard
                    clip: true

                    StyledFlickable {
                        id: pageFlick
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: pageColumn.y + pageColumn.implicitHeight
                            + Tokens.settingsColumnBottom

                        ColumnLayout {
                            id: pageColumn
                            x: Math.round((pageFlick.width - width) / 2)
                            y: 20 + root.pageTopMargin
                            width: Math.min(pageFlick.width, Tokens.settingsColumnWidth)
                                - 2 * Tokens.settingsColumnMargin
                            spacing: 24

                            PageTitle {
                                icon: root.searching ? "search" : root.currentCategory.icon
                                iconRotation: root.searching ? 0 : root.currentCategory.iconRotation ?? 0
                                sides: root.searching ? 9 : root.currentCategory.sides
                                text: !root.searching ? root.currentCategory.title
                                    : root.matchTotal === 0 ? Translation.tr("No results")
                                    : root.matchTotal + " " + (root.matchTotal === 1
                                        ? Translation.tr("result") : Translation.tr("results"))
                            }

                            NoResults {
                                visible: root.searching && root.matchTotal === 0
                                query: searchField.text.trim()
                                onClearRequested: root.clearSearch()
                            }

                    SettingsPage {
                        id: quickPage
                        category: root.categoryIndex[0]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Wallpaper and colors")
                            preview: WallpaperHero {}

                            SettingsSchemeRow {}
                            SettingsSwitchRow {
                                icon: "ev_shadow"
                                text: Translation.tr("Transparency")
                                checked: ShellSettings.transparency
                                onToggled: (value) => ShellSettings.setTransparency(value)
                            }
                            SettingsSwitchRow {
                                icon: "auto_awesome"
                                text: Translation.tr("Automatic transparency amount")
                                description: Translation.tr("Picks the amount from the colors of the wallpaper")
                                available: ShellSettings.transparency
                                checked: ShellSettings.transparencyAuto
                                onToggled: (value) => ShellSettings.setTransparencyAuto(value)
                            }
                            SettingsSliderRow {
                                icon: "opacity"
                                text: Translation.tr("Transparency amount")
                                description: Translation.tr("For the bar, dock, sidebars and other blurred panels")
                                available: ShellSettings.transparency && !ShellSettings.transparencyAuto
                                // Shows the automatic amount while that is used
                                value: 100 * (ShellSettings.transparency && ShellSettings.transparencyAuto
                                    ? Theme.c.backgroundTransparency : ShellSettings.transparencyAmount)
                                from: 0
                                to: 100 * Tokens.maxBackgroundTransparency
                                unit: "%"
                                onMoved: (value) => ShellSettings.setTransparencyAmount(value / 100)
                            }
                            SettingsSwitchRow {
                                icon: "blur_on"
                                text: Translation.tr("Blur")
                                checked: ShellSettings.blur
                                onToggled: (value) => ShellSettings.setBlur(value)
                            }
                            SettingsSliderRow {
                                icon: "lens_blur"
                                text: Translation.tr("Blur amount")
                                available: ShellSettings.blur
                                value: ShellSettings.blurSize * 5
                                from: 5
                                to: 100
                                stepSize: 5
                                unit: "%"
                                onMoved: (value) => ShellSettings.setBlurSize(value / 5)
                            }
                            SettingsChoiceRow {
                                icon: "layers"
                                text: Translation.tr("Behind panels")
                                description: Translation.tr("What shows through translucent panels. Needs Transparency and Blur")
                                available: ShellSettings.transparency && ShellSettings.blur
                                options: [
                                    { value: false, label: Translation.tr("Wallpaper") },
                                    { value: true, label: Translation.tr("Windows") }
                                ]
                                currentValue: ShellSettings.blurWindows
                                onSelected: (value) => ShellSettings.setBlurWindows(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Bar and screen")
                            preview: SettingsBarPreview {}

                            SettingsChoiceRow {
                                icon: "dock_to_bottom"
                                text: Translation.tr("Position")
                                searchable: false
                                wide: true
                                options: root.barPositionOptions
                                currentValue: ShellState.barPosition
                                onSelected: (value) => ShellState.setBarPosition(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "toolbar"
                                text: Translation.tr("Style")
                                searchable: false
                                options: root.barStyleOptions
                                currentValue: ShellState.barStyle
                                onSelected: (value) => ShellState.setBarStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "rounded_corner"
                                text: Translation.tr("Rounded screen corners")
                                options: [
                                    { value: 0, label: Translation.tr("Never") },
                                    { value: 1, label: Translation.tr("Always") },
                                    { value: 2, label: Translation.tr("Unless fullscreen") }
                                ]
                                currentValue: ShellSettings.fakeScreenRounding
                                onSelected: (value) => ShellSettings.setFakeScreenRounding(Number(value))
                            }
                        }
                    }

                    SettingsPage {
                        id: generalPage
                        category: root.categoryIndex[1]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Audio")

                            SettingsSwitchRow {
                                icon: "hearing"
                                text: Translation.tr("Earbang protection")
                                description: Translation.tr("Prevents abrupt increments and restricts volume limit")
                                checked: ShellSettings.audioProtection
                                onToggled: (value) => ShellSettings.setAudioProtection(value)
                            }
                            SettingsNumberRow {
                                icon: "arrow_warm_up"
                                text: Translation.tr("Max allowed increase")
                                available: ShellSettings.audioProtection
                                value: ShellSettings.audioProtectionMaxIncrease
                                from: 0
                                to: 100
                                stepSize: 2
                                unit: "%"
                                onEdited: (value) => ShellSettings.setAudioProtectionMaxIncrease(value)
                            }
                            SettingsNumberRow {
                                icon: "vertical_align_top"
                                text: Translation.tr("Volume limit")
                                available: ShellSettings.audioProtection
                                value: ShellSettings.audioProtectionMaxAllowed
                                from: 0
                                to: 154
                                stepSize: 2
                                unit: "%"
                                onEdited: (value) => ShellSettings.setAudioProtectionMaxAllowed(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Language and AI")

                            SettingsSelectRow {
                                icon: "translate"
                                text: Translation.tr("Interface language")
                                description: Translation.tr("Auto uses your system's locale")
                                options: root.languageOptions
                                value: ShellSettings.uiLanguage
                                onSelected: (value) => ShellSettings.setUiLanguage(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "neurology"
                                text: Translation.tr("AI")
                                options: [
                                    { value: 0, label: Translation.tr("No"), icon: "close" },
                                    { value: 1, label: Translation.tr("Yes"), icon: "check" },
                                    { value: 2, label: Translation.tr("Local only"), icon: "sync_saved_locally" }
                                ]
                                currentValue: ShellSettings.aiChatPolicy
                                onSelected: (value) => ShellSettings.setAiChatPolicy(Number(value))
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Time")

                            SettingsChoiceRow {
                                icon: "schedule"
                                text: Translation.tr("Format")
                                options: root.timeFormatOptions
                                currentValue: ShellSettings.timeFormat
                                onSelected: (value) => ShellSettings.setTimeFormat(String(value))
                            }
                            SettingsSwitchRow {
                                icon: "pace"
                                text: Translation.tr("Second precision")
                                description: Translation.tr("Clocks show seconds accurately")
                                checked: ShellSettings.secondPrecision
                                onToggled: (value) => ShellSettings.setSecondPrecision(value)
                            }
                            SettingsSwitchRow {
                                icon: "cloud_sync"
                                text: Translation.tr("Network time (NTP)")
                                checked: root.ntp
                                onToggled: (value) => root.setNtp(value)
                            }
                            SettingsTextRow {
                                icon: "public"
                                text: Translation.tr("Time zone")
                                placeholder: "Europe/Berlin"
                                value: root.timezone
                                actionText: Translation.tr("Apply")
                                onEdited: (value) => root.tzDraft = value
                                onAccepted: root.applyTimezone()
                                onActionClicked: root.applyTimezone()
                            }
                        }
                    }

                    DisplayPage {
                        id: displayPage
                        category: root.categoryIndex[2]
                        currentKey: root.pageKey
                        query: root.query
                        active: root.searching || root.pageKey === pageKey
                        onOpenRequested: (group) => root.openGroup(pageKey, group)
                        onMessage: (text, isError) => root.showMessage(text, isError)
                    }

                    ConnectionsPage {
                        id: connectionsPage
                        category: root.categoryIndex[3]
                        currentKey: root.pageKey
                        query: root.query
                        active: root.searching || root.pageKey === pageKey
                        onOpenRequested: (group) => root.openGroup(pageKey, group)
                        onMessage: (text, isError) => root.showMessage(text, isError)
                        onConfirmRequested: (title, text, accept) =>
                            confirmDialog.ask(title, text, accept)
                    }

                    PowerPage {
                        id: powerPage
                        category: root.categoryIndex[4]
                        currentKey: root.pageKey
                        query: root.query
                        active: root.searching || root.pageKey === pageKey
                        onOpenRequested: (group) => root.openGroup(pageKey, group)
                        onMessage: (text, isError) => root.showMessage(text, isError)
                    }

                    SettingsPage {
                        id: barPage
                        category: root.categoryIndex[5]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Layout")
                            preview: SettingsBarPreview {}

                            SettingsChoiceRow {
                                icon: "dock_to_bottom"
                                text: Translation.tr("Position")
                                wide: true
                                options: root.barPositionOptions
                                currentValue: ShellState.barPosition
                                onSelected: (value) => ShellState.setBarPosition(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "toolbar"
                                text: Translation.tr("Style")
                                options: root.barStyleOptions
                                currentValue: ShellState.barStyle
                                onSelected: (value) => ShellState.setBarStyle(String(value))
                            }
                            SettingsSwitchRow {
                                icon: "compress"
                                text: Translation.tr("Compact Islands")
                                description: Translation.tr("Smaller islands, without the app name in the window title")
                                relevant: Tokens.barIsIslands(ShellState.barStyle)
                                checked: ShellSettings.barCompactIslands
                                onToggled: (value) => ShellSettings.setBarCompactIslands(value)
                            }
                            SettingsChoiceRow {
                                icon: "view_week"
                                text: Translation.tr("Groups")
                                // Islands are always separate pills (D-324)
                                relevant: !Tokens.barIsIslands(ShellState.barStyle)
                                options: [
                                    { value: false, label: Translation.tr("Pills"), icon: "location_chip" },
                                    { value: true, label: Translation.tr("Line-separated"), icon: "split_scene" }
                                ]
                                currentValue: ShellSettings.barBorderless
                                onSelected: (value) => ShellSettings.setBarBorderless(Boolean(value))
                            }
                            SettingsSwitchRow {
                                icon: "border_style"
                                text: Translation.tr("Border")
                                description: Translation.tr("For the Float and Islands styles")
                                enabled: Tokens.barIsInset(ShellState.barStyle)
                                checked: ShellSettings.barBorder
                                onToggled: (value) => ShellSettings.setBarBorder(value)
                            }
                            SettingsSwitchRow {
                                icon: "visibility_off"
                                text: Translation.tr("Automatically hide")
                                checked: ShellSettings.barAutoHide
                                onToggled: (value) => ShellSettings.setBarAutoHide(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Utility buttons")

                            SettingsSwitchRow {
                                icon: "screenshot_region"
                                text: Translation.tr("Screen snip")
                                checked: ShellSettings.barUtilShowScreenSnip
                                onToggled: (value) => ShellSettings.setBarUtilShowScreenSnip(value)
                            }
                            SettingsSwitchRow {
                                icon: "colorize"
                                text: Translation.tr("Color picker")
                                checked: ShellSettings.barUtilShowColorPicker
                                onToggled: (value) => ShellSettings.setBarUtilShowColorPicker(value)
                            }
                            SettingsSwitchRow {
                                icon: "mic"
                                text: Translation.tr("Mic toggle")
                                checked: ShellSettings.barUtilShowMicToggle
                                onToggled: (value) => ShellSettings.setBarUtilShowMicToggle(value)
                            }
                            SettingsSwitchRow {
                                icon: "dark_mode"
                                text: Translation.tr("Dark/Light toggle")
                                checked: ShellSettings.barUtilShowDarkModeToggle
                                onToggled: (value) => ShellSettings.setBarUtilShowDarkModeToggle(value)
                            }
                            SettingsSwitchRow {
                                icon: "speed"
                                text: Translation.tr("Performance profile toggle")
                                checked: ShellSettings.barUtilShowPerformanceProfileToggle
                                onToggled: (value) => ShellSettings.setBarUtilShowPerformanceProfileToggle(value)
                            }
                            SettingsSwitchRow {
                                icon: "videocam"
                                text: Translation.tr("Record")
                                checked: ShellSettings.barUtilShowScreenRecord
                                onToggled: (value) => ShellSettings.setBarUtilShowScreenRecord(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Workspaces")

                            SettingsSwitchRow {
                                icon: "counter_1"
                                text: Translation.tr("Always show numbers")
                                checked: ShellSettings.workspaceAlwaysShowNumbers
                                onToggled: (value) => ShellSettings.setWorkspaceAlwaysShowNumbers(value)
                            }
                            SettingsSwitchRow {
                                icon: "award_star"
                                text: Translation.tr("Show app icons")
                                checked: ShellSettings.workspaceShowAppIcons
                                onToggled: (value) => ShellSettings.setWorkspaceShowAppIcons(value)
                            }
                            SettingsSwitchRow {
                                icon: "colors"
                                text: Translation.tr("Tint app icons")
                                available: ShellSettings.workspaceShowAppIcons
                                checked: ShellSettings.workspaceMonochromeIcons
                                onToggled: (value) => ShellSettings.setWorkspaceMonochromeIcons(value)
                            }
                            SettingsNumberRow {
                                icon: "view_column"
                                text: Translation.tr("Workspaces shown")
                                value: ShellSettings.workspaceShown
                                from: 1
                                to: 30
                                onEdited: (value) => ShellSettings.setWorkspaceShown(value)
                            }
                            SettingsNumberRow {
                                icon: "touch_long"
                                text: Translation.tr("Number show delay")
                                description: Translation.tr("When pressing Super")
                                value: ShellSettings.workspaceShowNumberDelay
                                from: 0
                                to: 1000
                                stepSize: 50
                                unit: " ms"
                                onEdited: (value) => ShellSettings.setWorkspaceShowNumberDelay(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Notifications")

                            SettingsSwitchRow {
                                icon: "counter_2"
                                text: Translation.tr("Show unread count")
                                description: Translation.tr("Replaces the dot on the notification icon")
                                checked: ShellSettings.barUnreadCount
                                onToggled: (value) => ShellSettings.setBarUnreadCount(value)
                            }
                            SettingsSwitchRow {
                                icon: "do_not_disturb_on"
                                text: Translation.tr("Do Not Disturb")
                                description: Translation.tr("Popups are hidden but still kept in the history")
                                checked: ShellState.dnd
                                onToggled: (value) => ShellState.setDnd(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Tray")

                            SettingsSwitchRow {
                                icon: "keep"
                                text: Translation.tr("Make icons pinned by default")
                                description: Translation.tr("Pinned icons then move to the overflow popup")
                                checked: ShellSettings.trayInvertPinnedItems
                                onToggled: (value) => ShellSettings.setTrayInvertPinnedItems(value)
                            }
                            SettingsSwitchRow {
                                icon: "colors"
                                text: Translation.tr("Tint icons")
                                description: Translation.tr("Match tray icons to the rest of the bar")
                                checked: ShellSettings.trayMonochromeIcons
                                onToggled: (value) => ShellSettings.setTrayMonochromeIcons(value)
                            }
                        }
                    }

                    SettingsPage {
                        id: backgroundPage
                        category: root.categoryIndex[6]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Clock")
                            preview: SettingsClockPreview {}

                            SettingsSwitchRow {
                                icon: "visibility"
                                text: Translation.tr("Show clock")
                                checked: ShellSettings.bgClockEnable
                                onToggled: (value) => ShellSettings.setBgClockEnable(value)
                            }
                            SettingsChoiceRow {
                                icon: "cookie"
                                text: Translation.tr("Style")
                                options: root.bgClockStyleOptions
                                currentValue: ShellSettings.bgClockStyle
                                onSelected: (value) => ShellSettings.setBgClockStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "open_with"
                                text: Translation.tr("Placement")
                                wide: true
                                options: root.bgPlacementOptions
                                currentValue: ShellSettings.bgClockPlacementStrategy
                                onSelected: (value) => ShellSettings.setBgClockPlacementStrategy(String(value))
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Cookie clock")
                            available: ShellSettings.bgClockStyle === "cookie"
                            unavailableText: Translation.tr("Only with the Cookie style")

                            SettingsNumberRow {
                                icon: "add_triangle"
                                text: Translation.tr("Sides")
                                value: ShellSettings.bgCookieSides
                                from: 0
                                to: 40
                                onEdited: (value) => ShellSettings.setBgCookieSides(value)
                            }
                            SettingsChoiceRow {
                                icon: "graph_6"
                                text: Translation.tr("Dial")
                                wide: true
                                options: [
                                    { value: "none", label: Translation.tr("None"), icon: "block" },
                                    { value: "dots", label: Translation.tr("Dots"), icon: "graph_6" },
                                    { value: "full", label: Translation.tr("Full"), icon: "history_toggle_off" },
                                    { value: "numbers", label: Translation.tr("Numbers"), icon: "counter_1" }
                                ]
                                currentValue: ShellSettings.bgCookieDialNumberStyle
                                onSelected: (value) => ShellSettings.setBgCookieDialNumberStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "hourglass"
                                text: Translation.tr("Hour hand")
                                wide: true
                                options: [
                                    { value: "hide", label: Translation.tr("Hide"), icon: "block" },
                                    { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
                                    { value: "hollow", label: Translation.tr("Hollow"), icon: "circle" },
                                    { value: "fill", label: Translation.tr("Fill"), icon: "eraser_size_5" }
                                ]
                                currentValue: ShellSettings.bgCookieHourHandStyle
                                onSelected: (value) => ShellSettings.setBgCookieHourHandStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "timer"
                                text: Translation.tr("Minute hand")
                                wide: true
                                options: [
                                    { value: "hide", label: Translation.tr("Hide"), icon: "block" },
                                    { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
                                    { value: "thin", label: Translation.tr("Thin"), icon: "line_end" },
                                    { value: "medium", label: Translation.tr("Medium"), icon: "eraser_size_2" },
                                    { value: "bold", label: Translation.tr("Bold"), icon: "eraser_size_4" }
                                ]
                                currentValue: ShellSettings.bgCookieMinuteHandStyle
                                onSelected: (value) => ShellSettings.setBgCookieMinuteHandStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "timer_3"
                                text: Translation.tr("Second hand")
                                wide: true
                                options: [
                                    { value: "hide", label: Translation.tr("Hide"), icon: "block" },
                                    { value: "classic", label: Translation.tr("Classic"), icon: "radio" },
                                    { value: "line", label: Translation.tr("Line"), icon: "line_end" },
                                    { value: "dot", label: Translation.tr("Dot"), icon: "adjust" }
                                ]
                                currentValue: ShellSettings.bgCookieSecondHandStyle
                                onSelected: (value) => ShellSettings.setBgCookieSecondHandStyle(String(value))
                            }
                            SettingsChoiceRow {
                                icon: "event"
                                text: Translation.tr("Date")
                                wide: true
                                options: [
                                    { value: "hide", label: Translation.tr("Hide"), icon: "block" },
                                    { value: "bubble", label: Translation.tr("Bubble"), icon: "bubble_chart" },
                                    { value: "border", label: Translation.tr("Border"), icon: "rotate_right" },
                                    { value: "rect", label: Translation.tr("Rect"), icon: "rectangle" }
                                ]
                                currentValue: ShellSettings.bgCookieDateStyle
                                onSelected: (value) => ShellSettings.setBgCookieDateStyle(String(value))
                            }
                            SettingsSwitchRow {
                                icon: "wb_twilight"
                                text: Translation.tr("Hour marks")
                                description: Translation.tr("Needs the Dots or Full dial")
                                available: ShellSettings.bgCookieDialNumberStyle === "dots"
                                    || ShellSettings.bgCookieDialNumberStyle === "full"
                                checked: ShellSettings.bgCookieHourMarks
                                onToggled: (value) => ShellSettings.setBgCookieHourMarks(value)
                            }
                            SettingsSwitchRow {
                                icon: "123"
                                text: Translation.tr("Digits in the middle")
                                description: Translation.tr("Not available with the Numbers dial")
                                available: ShellSettings.bgCookieDialNumberStyle !== "numbers"
                                checked: ShellSettings.bgCookieTimeIndicators
                                onToggled: (value) => ShellSettings.setBgCookieTimeIndicators(value)
                            }
                            SettingsSwitchRow {
                                icon: "rotate_right"
                                text: Translation.tr("Constantly rotate")
                                description: Translation.tr("Extremely expensive: expect 50% usage on Intel UHD Graphics")
                                checked: ShellSettings.bgCookieConstantlyRotate
                                onToggled: (value) => ShellSettings.setBgCookieConstantlyRotate(value)
                            }
                            SettingsSwitchRow {
                                icon: "airwave"
                                text: Translation.tr("Sine wave shape")
                                description: Translation.tr("Softer, but with less impressive morphing")
                                checked: ShellSettings.bgCookieUseSineCookie
                                onToggled: (value) => ShellSettings.setBgCookieUseSineCookie(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Digital clock")
                            available: ShellSettings.bgClockStyle === "digital"
                            unavailableText: Translation.tr("Only with the Digital style")

                            SettingsSwitchRow {
                                icon: "vertical_distribute"
                                text: Translation.tr("Vertical")
                                checked: ShellSettings.bgDigitalVertical
                                onToggled: (value) => ShellSettings.setBgDigitalVertical(value)
                            }
                            SettingsSwitchRow {
                                icon: "animation"
                                text: Translation.tr("Animate time change")
                                checked: ShellSettings.bgDigitalAnimateChange
                                onToggled: (value) => ShellSettings.setBgDigitalAnimateChange(value)
                            }
                            SettingsSwitchRow {
                                icon: "date_range"
                                text: Translation.tr("Show date")
                                checked: ShellSettings.bgDigitalShowDate
                                onToggled: (value) => ShellSettings.setBgDigitalShowDate(value)
                            }
                            SettingsSwitchRow {
                                icon: "format_align_left"
                                text: Translation.tr("Adaptive alignment")
                                description: Translation.tr("Follows the clock's position on the screen")
                                checked: ShellSettings.bgDigitalAdaptiveAlignment
                                onToggled: (value) => ShellSettings.setBgDigitalAdaptiveAlignment(value)
                            }
                            SettingsSelectRow {
                                icon: "font_download"
                                text: Translation.tr("Font")
                                options: root.fontOptionsFor(ShellSettings.bgDigitalFontFamily)
                                value: ShellSettings.bgDigitalFontFamily
                                onSelected: (value) => ShellSettings.setBgDigitalFontFamily(String(value))
                            }
                            SettingsSliderRow {
                                icon: "format_bold"
                                text: Translation.tr("Font weight")
                                value: ShellSettings.bgDigitalFontWeight
                                from: 1
                                to: 1000
                                onMoved: (value) => ShellSettings.setBgDigitalFontWeight(value)
                            }
                            SettingsSliderRow {
                                icon: "format_size"
                                text: Translation.tr("Font size")
                                value: ShellSettings.bgDigitalFontSize
                                from: 50
                                to: 700
                                onMoved: (value) => ShellSettings.setBgDigitalFontSize(value)
                            }
                            SettingsSliderRow {
                                icon: "width"
                                text: Translation.tr("Font width")
                                description: Translation.tr("Only for some fonts, like Google Sans Flex")
                                value: ShellSettings.bgDigitalFontWidth
                                from: 25
                                to: 125
                                onMoved: (value) => ShellSettings.setBgDigitalFontWidth(value)
                            }
                            SettingsSliderRow {
                                icon: "line_curve"
                                text: Translation.tr("Font roundness")
                                description: Translation.tr("Only for some fonts, like Google Sans Flex")
                                value: ShellSettings.bgDigitalFontRoundness
                                from: 0
                                to: 100
                                onMoved: (value) => ShellSettings.setBgDigitalFontRoundness(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Quote")

                            SettingsSwitchRow {
                                icon: "format_quote"
                                text: Translation.tr("Show quote")
                                checked: ShellSettings.bgClockQuoteEnable
                                onToggled: (value) => ShellSettings.setBgClockQuoteEnable(value)
                            }
                            SettingsTextRow {
                                icon: "edit_note"
                                text: Translation.tr("Text")
                                available: ShellSettings.bgClockQuoteEnable
                                placeholder: Translation.tr("Quote")
                                value: ShellSettings.bgClockQuoteText
                                onEdited: (value) => ShellSettings.setBgClockQuoteText(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Weather")

                            SettingsSwitchRow {
                                icon: "partly_cloudy_day"
                                text: Translation.tr("Show weather")
                                checked: ShellSettings.bgWeatherEnable
                                onToggled: (value) => ShellSettings.setBgWeatherEnable(value)
                            }
                            SettingsChoiceRow {
                                icon: "open_with"
                                text: Translation.tr("Weather placement")
                                available: ShellSettings.bgWeatherEnable
                                wide: true
                                options: root.bgPlacementOptions
                                currentValue: ShellSettings.bgWeatherPlacementStrategy
                                onSelected: (value) => ShellSettings.setBgWeatherPlacementStrategy(String(value))
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Parallax")

                            SettingsSwitchRow {
                                icon: "unfold_more_double"
                                text: Translation.tr("Vertical")
                                checked: ShellSettings.bgParallaxVertical
                                onToggled: (value) => ShellSettings.setBgParallaxVertical(value)
                            }
                            SettingsSwitchRow {
                                icon: "counter_1"
                                text: Translation.tr("Depends on workspace")
                                checked: ShellSettings.bgParallaxEnableWorkspace
                                onToggled: (value) => ShellSettings.setBgParallaxEnableWorkspace(value)
                            }
                            SettingsSwitchRow {
                                icon: "side_navigation"
                                text: Translation.tr("Depends on sidebars")
                                checked: ShellSettings.bgParallaxEnableSidebar
                                onToggled: (value) => ShellSettings.setBgParallaxEnableSidebar(value)
                            }
                            SettingsNumberRow {
                                icon: "loupe"
                                text: Translation.tr("Preferred wallpaper zoom")
                                value: Math.round(ShellSettings.bgParallaxWorkspaceZoom * 100)
                                from: 10
                                to: 200
                                unit: "%"
                                onEdited: (value) => ShellSettings.setBgParallaxWorkspaceZoom(value / 100)
                            }
                        }
                    }

                    // Lock screen designs and options (D-336). Hyprlock draws its own
                    // screen, so the look is not available with it.
                    SettingsPage {
                        id: lockPage
                        category: root.categoryIndex[7]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Design")
                            preview: SettingsLockPreview {
                                width: parent ? parent.width : 0
                                height: implicitHeight
                                radius: Tokens.settingsHeroRadius
                                opacity: ShellSettings.lockUseHyprlock ? 0.35 : 1
                            }

                            SettingsLockDesignRow {
                                icon: "lock"
                                text: Translation.tr("Design")
                                description: ShellSettings.lockUseHyprlock
                                    ? Translation.tr("Not used while Hyprlock is the lock screen") : ""
                                available: !ShellSettings.lockUseHyprlock
                                options: root.lockDesignOptions
                                currentValue: ShellSettings.lockDesign
                                onSelected: (value) => ShellSettings.setLockDesign(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Background")

                            SettingsChoiceRow {
                                icon: "wallpaper"
                                text: Translation.tr("Picture")
                                description: Translation.tr("Remembered for each design")
                                wide: true
                                available: !ShellSettings.lockUseHyprlock
                                options: root.lockSourceOptions
                                currentValue: ShellSettings.lockLook.source
                                // Without a picture, the choice waits for the picker (D-338).
                                onSelected: (value) => {
                                    if (value === "image" && ShellSettings.lockLook.image === "")
                                        root.chooseLockImage()
                                    else
                                        ShellSettings.setLockLook("source", value)
                                }
                            }
                            SettingsImageRow {
                                icon: "imagesmode"
                                text: Translation.tr("Image file")
                                available: !ShellSettings.lockUseHyprlock
                                relevant: ShellSettings.lockLook.source === "image"
                                value: ShellSettings.lockLook.image
                                onChooseClicked: root.chooseLockImage()
                            }
                            SettingsSwitchRow {
                                icon: "blur_on"
                                text: Translation.tr("Blur")
                                available: !ShellSettings.lockUseHyprlock
                                relevant: ShellSettings.lockLook.source !== "color"
                                checked: ShellSettings.lockLook.blur
                                onToggled: (value) => ShellSettings.setLockLook("blur", value)
                            }
                            SettingsNumberRow {
                                icon: "loupe"
                                text: Translation.tr("Extra wallpaper zoom")
                                available: !ShellSettings.lockUseHyprlock
                                relevant: ShellSettings.lockLook.source !== "color"
                                    && ShellSettings.lockLook.blur
                                value: Math.round(ShellSettings.lockBlurExtraZoom * 100)
                                from: 1
                                to: 150
                                stepSize: 2
                                unit: "%"
                                onEdited: (value) => ShellSettings.setLockBlurExtraZoom(value / 100)
                            }
                            SettingsSliderRow {
                                icon: "brightness_medium"
                                text: Translation.tr("Dimming")
                                description: Translation.tr("Bright pictures are always dimmed enough to read the clock")
                                available: !ShellSettings.lockUseHyprlock
                                relevant: ShellSettings.lockLook.source !== "color"
                                value: ShellSettings.lockLook.dim
                                from: 0
                                to: 90
                                stepSize: 5
                                unit: "%"
                                onMoved: (value) => ShellSettings.setLockLook("dim", value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Show on the lock screen")

                            SettingsSwitchRow {
                                icon: "calendar_today"
                                text: Translation.tr("Date")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockShowDate
                                onToggled: (value) => ShellSettings.setLockShowDate(value)
                            }
                            SettingsSwitchRow {
                                icon: "person"
                                text: Translation.tr("User")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockShowUser
                                onToggled: (value) => ShellSettings.setLockShowUser(value)
                            }
                            SettingsSwitchRow {
                                icon: "keyboard_alt"
                                text: Translation.tr("Keyboard layout")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockShowLayout
                                onToggled: (value) => ShellSettings.setLockShowLayout(value)
                            }
                            SettingsSwitchRow {
                                icon: "battery_android_full"
                                text: Translation.tr("Battery")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockShowBattery
                                onToggled: (value) => ShellSettings.setLockShowBattery(value)
                            }
                            SettingsSwitchRow {
                                icon: "power_settings_new"
                                text: Translation.tr("Power buttons")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockShowPower
                                onToggled: (value) => ShellSettings.setLockShowPower(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Password field")

                            SettingsSwitchRow {
                                icon: "shapes"
                                text: Translation.tr("Varying shapes for password characters")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockMaterialShapeChars
                                onToggled: (value) => ShellSettings.setLockMaterialShapeChars(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Security and startup")

                            SettingsSwitchRow {
                                icon: "settings_power"
                                text: Translation.tr("Require password to power off or restart")
                                description: Translation.tr("Holding the power button still forces a shutdown")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockRequirePasswordToPower
                                onToggled: (value) => ShellSettings.setLockRequirePasswordToPower(value)
                            }
                            SettingsSwitchRow {
                                icon: "key_vertical"
                                text: Translation.tr("Also unlock keyring")
                                description: Translation.tr("Useful with lock on startup instead of a display manager")
                                available: !ShellSettings.lockUseHyprlock
                                checked: ShellSettings.lockUnlockKeyring
                                onToggled: (value) => ShellSettings.setLockUnlockKeyring(value)
                            }
                            SettingsSwitchRow {
                                icon: "account_circle"
                                text: Translation.tr("Lock on startup")
                                checked: ShellSettings.lockLaunchOnStartup
                                onToggled: (value) => ShellSettings.setLockLaunchOnStartup(value)
                            }
                            SettingsSwitchRow {
                                icon: "water_drop"
                                text: Translation.tr("Use Hyprlock instead of Quickshell")
                                description: Translation.tr("For fingerprint unlock")
                                checked: ShellSettings.lockUseHyprlock
                                onToggled: (value) => ShellSettings.setLockUseHyprlock(value)
                            }
                        }
                    }

                    SettingsPage {
                        id: interfacePage
                        category: root.categoryIndex[8]
                        currentKey: root.pageKey
                        query: root.query
                        spacing: searching ? Tokens.settingsGroupSpacing : Tokens.settingsFoldSpacing
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Settings window")
                            icon: "settings"
                            description: Translation.tr("Tiling or floating")
                            foldable: true

                            SettingsChoiceRow {
                                icon: "select_window_2"
                                text: Translation.tr("Window mode")
                                options: [
                                    { value: "tiling", label: Translation.tr("Tiling"), icon: "view_quilt" },
                                    { value: "floating", label: Translation.tr("Floating"), icon: "picture_in_picture" }
                                ]
                                currentValue: ShellSettings.settingsWindowMode
                                onSelected: (value) => ShellSettings.setSettingsWindowMode(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("App launcher")
                            icon: "apps"
                            description: Translation.tr("Style, layout, recent apps, ranking and hidden apps")
                            foldable: true

                            SettingsLockDesignRow {
                                icon: "style"
                                text: Translation.tr("Style")
                                options: [
                                    { value: "shelf", label: Translation.tr("Shelf") },
                                    { value: "stage", label: Translation.tr("Stage") }
                                ]
                                currentValue: ShellSettings.launcherStyle
                                preview: Component { SettingsLauncherPreview {} }
                                onSelected: (value) => ShellSettings.setLauncherStyle(value)
                            }
                            SettingsChoiceRow {
                                icon: "grid_view"
                                text: Translation.tr("App layout")
                                description: Translation.tr("For the Shelf style. Search results are always a list")
                                relevant: ShellSettings.launcherStyle === "shelf"
                                options: [
                                    { value: "list", label: Translation.tr("List"), icon: "view_list" },
                                    { value: "grid", label: Translation.tr("Grid"), icon: "grid_view" }
                                ]
                                currentValue: ShellSettings.launcherLayout
                                onSelected: (value) => ShellSettings.setLauncherLayout(String(value))
                            }
                            SettingsSwitchRow {
                                icon: "blur_on"
                                text: Translation.tr("Blur everything behind")
                                description: ShellSettings.blur
                                    ? Translation.tr("For the Shelf style. Otherwise only the launcher is frosted")
                                    : Translation.tr("Needs Blur in Quick settings")
                                relevant: ShellSettings.launcherStyle === "shelf"
                                available: ShellSettings.blur
                                checked: ShellSettings.launcherBlurBackground
                                onToggled: (value) => ShellSettings.setLauncherBlurBackground(value)
                            }
                            SettingsSwitchRow {
                                icon: "history"
                                text: Translation.tr("Show recent apps")
                                checked: ShellSettings.launcherShowRecent
                                onToggled: (value) => ShellSettings.setLauncherShowRecent(value)
                            }
                            SettingsNumberRow {
                                icon: "tag"
                                text: Translation.tr("Number of recent apps")
                                relevant: ShellSettings.launcherShowRecent
                                value: ShellSettings.launcherRecentCount
                                from: 4
                                to: 8
                                onEdited: (value) => ShellSettings.setLauncherRecentCount(value)
                            }
                            SettingsSwitchRow {
                                icon: "trending_up"
                                text: Translation.tr("Rank by usage")
                                description: Translation.tr("Apps you open often come first in search results")
                                checked: ShellSettings.launcherRankByUsage
                                onToggled: (value) => ShellSettings.setLauncherRankByUsage(value)
                            }
                            SettingsSwitchRow {
                                icon: "select_window"
                                text: Translation.tr("Show open windows in results")
                                checked: ShellSettings.launcherShowWindows
                                onToggled: (value) => ShellSettings.setLauncherShowWindows(value)
                            }
                            SettingsRow {
                                icon: "delete_history"
                                text: Translation.tr("Launch history")
                                description: LauncherHistory.enabled
                                    ? Translation.tr("Used for recent apps and the ranking")
                                    : Translation.tr("Not recorded while recent apps and ranking are off")
                                keywords: Translation.tr("Clear")

                                SettingsButton {
                                    tonal: true
                                    enabled: !LauncherHistory.empty
                                    opacity: enabled ? 1 : 0.45
                                    text: Translation.tr("Clear")
                                    onClicked: {
                                        LauncherHistory.clear()
                                        root.showMessage(Translation.tr("Launch history cleared"), false)
                                    }
                                }
                            }
                            SettingsRow {
                                icon: "visibility_off"
                                text: Translation.tr("Hidden apps")
                                description: ShellSettings.launcherHiddenApps.length > 0 ? ""
                                    : Translation.tr("None. Right-click an app in the launcher to hide it")
                                stacked: ShellSettings.launcherHiddenApps.length > 0
                                below: Repeater {
                                    model: ShellSettings.launcherHiddenApps

                                    RowLayout {
                                        id: hiddenApp
                                        required property string modelData
                                        // Not byId(): the entries are loaded after this row.
                                        readonly property var entry: DesktopEntries.applications.values
                                            .find(app => app.id === modelData) || null

                                        Layout.fillWidth: true
                                        spacing: Tokens.settingsItemGap

                                        LauncherAppIcon {
                                            size: Tokens.settingsItemIconSize
                                            icon: String(hiddenApp.entry?.icon || "")
                                        }
                                        StyledText {
                                            Layout.fillWidth: true
                                            text: String(hiddenApp.entry?.name || hiddenApp.modelData)
                                            elide: Text.ElideRight
                                            color: Theme.c.colOnSurface
                                        }
                                        SettingsButton {
                                            tonal: true
                                            text: Translation.tr("Restore")
                                            onClicked: ShellSettings.setLauncherAppHidden(
                                                hiddenApp.modelData, false)
                                        }
                                    }
                                }
                            }
                            SettingsRow {
                                icon: "search"
                                text: Translation.tr("Search prefixes and web search")
                                description: Translation.tr("On the Services page")
                                searchable: false
                                clickable: true
                                onClicked: root.openGroup("services", searchGroup)

                                Icon {
                                    name: "arrow_forward"
                                    color: Theme.c.colOnSurfaceVariant
                                }
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Cheat sheet")
                            icon: "keyboard"
                            description: Translation.tr("Key symbols and text sizes")
                            foldable: true

                            SettingsChoiceRow {
                                icon: "keyboard_command_key"
                                text: Translation.tr("Super key symbol")
                                wide: true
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
                                currentValue: ShellSettings.cheatsheetSuperKey
                                onSelected: (value) => ShellSettings.setCheatsheetSuperKey(String(value))
                            }
                            SettingsSwitchRow {
                                icon: "keyboard_option_key"
                                text: Translation.tr("macOS-like symbols for modifier keys")
                                checked: ShellSettings.cheatsheetUseMacSymbol
                                onToggled: (value) => ShellSettings.setCheatsheetUseMacSymbol(value)
                            }
                            SettingsSwitchRow {
                                icon: "function"
                                text: Translation.tr("Symbols for function keys")
                                checked: ShellSettings.cheatsheetUseFnSymbol
                                onToggled: (value) => ShellSettings.setCheatsheetUseFnSymbol(value)
                            }
                            SettingsSwitchRow {
                                icon: "mouse"
                                text: Translation.tr("Symbols for mouse")
                                description: Translation.tr("For scroll and mouse button names")
                                checked: ShellSettings.cheatsheetUseMouseSymbol
                                onToggled: (value) => ShellSettings.setCheatsheetUseMouseSymbol(value)
                            }
                            SettingsSwitchRow {
                                icon: "highlight_keyboard_focus"
                                text: Translation.tr("Split buttons")
                                description: Translation.tr("Show modifiers and keys as separate keycaps")
                                checked: ShellSettings.cheatsheetSplitButtons
                                onToggled: (value) => ShellSettings.setCheatsheetSplitButtons(value)
                            }
                            SettingsNumberRow {
                                icon: "format_size"
                                text: Translation.tr("Keybind font size")
                                value: ShellSettings.cheatsheetKeyFontSize
                                from: 8
                                to: 30
                                unit: " px"
                                onEdited: (value) => ShellSettings.setCheatsheetKeyFontSize(value)
                            }
                            SettingsNumberRow {
                                icon: "format_size"
                                text: Translation.tr("Description font size")
                                value: ShellSettings.cheatsheetCommentFontSize
                                from: 8
                                to: 30
                                unit: " px"
                                onEdited: (value) => ShellSettings.setCheatsheetCommentFontSize(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Dock")
                            icon: "call_to_action"
                            description: Translation.tr("Reveal, pinning and icon tint")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "visibility"
                                text: Translation.tr("Show dock")
                                checked: ShellSettings.dockEnable
                                onToggled: (value) => ShellSettings.setDockEnable(value)
                            }
                            SettingsSwitchRow {
                                icon: "highlight_mouse_cursor"
                                text: Translation.tr("Hover to reveal")
                                available: ShellSettings.dockEnable
                                checked: ShellSettings.dockHoverToReveal
                                onToggled: (value) => ShellSettings.setDockHoverToReveal(value)
                            }
                            SettingsSwitchRow {
                                icon: "keep"
                                text: Translation.tr("Pinned on startup")
                                available: ShellSettings.dockEnable
                                checked: ShellSettings.dockPinnedOnStartup
                                onToggled: (value) => ShellSettings.setDockPinnedOnStartup(value)
                            }
                            SettingsSwitchRow {
                                icon: "colors"
                                text: Translation.tr("Tint dock icons")
                                available: ShellSettings.dockEnable
                                checked: ShellSettings.dockMonochromeIcons
                                onToggled: (value) => ShellSettings.setDockMonochromeIcons(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Popups and on-screen display")
                            icon: "notifications"
                            description: Translation.tr("How long they stay, and on which monitor")
                            foldable: true

                            SettingsNumberRow {
                                icon: "av_timer"
                                text: Translation.tr("Notification timeout")
                                description: Translation.tr("When the notification sets none")
                                value: ShellSettings.notifTimeout
                                from: 1000
                                to: 60000
                                stepSize: 1000
                                unit: " ms"
                                onEdited: (value) => ShellSettings.setNotifTimeout(value)
                            }
                            SettingsNumberRow {
                                icon: "av_timer"
                                text: Translation.tr("On-screen display timeout")
                                value: ShellSettings.osdTimeout
                                from: 100
                                to: 3000
                                stepSize: 100
                                unit: " ms"
                                onEdited: (value) => ShellSettings.setOsdTimeout(value)
                            }
                            SettingsSwitchRow {
                                icon: "monitor"
                                text: Translation.tr("Force specific monitor")
                                description: Translation.tr("Show notifications on one monitor only")
                                checked: ShellSettings.notifForceMonitorEnable
                                onToggled: (value) => ShellSettings.setNotifForceMonitorEnable(value)
                            }
                            SettingsChoiceRow {
                                icon: "desktop_windows"
                                text: Translation.tr("Monitor")
                                available: ShellSettings.notifForceMonitorEnable
                                options: root.monitorOptions
                                currentValue: ShellSettings.notifForceMonitorName
                                onSelected: (value) => ShellSettings.setNotifForceMonitorName(String(value))
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Overlay")
                            icon: "select_window"
                            description: Translation.tr("Animation, crosshair and floating image")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "high_density"
                                text: Translation.tr("Opening zoom animation")
                                checked: ShellSettings.overlayOpeningZoomAnimation
                                onToggled: (value) => ShellSettings.setOverlayOpeningZoomAnimation(value)
                            }
                            SettingsSwitchRow {
                                icon: "texture"
                                text: Translation.tr("Darken screen")
                                checked: ShellSettings.overlayDarkenScreen
                                onToggled: (value) => ShellSettings.setOverlayDarkenScreen(value)
                            }
                            SettingsTextRow {
                                icon: "point_scan"
                                text: Translation.tr("Crosshair code")
                                description: Translation.tr("In Valorant's format. Press Super+G to open the overlay and pin it")
                                value: ShellSettings.crosshairCode
                                actionText: Translation.tr("Open editor")
                                actionIcon: "open_in_new"
                                onEdited: (value) => ShellSettings.setCrosshairCode(value)
                                onActionClicked: Qt.openUrlExternally(
                                    "https://www.vcrdb.net/builder?c=" + ShellSettings.crosshairCode)
                            }
                            SettingsTextRow {
                                icon: "imagesmode"
                                text: Translation.tr("Floating image source")
                                placeholder: Translation.tr("Image URL or path")
                                value: ShellSettings.overlayFloatingImageSource
                                onEdited: (value) => ShellSettings.setOverlayFloatingImageSource(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Region selector")
                            icon: "screenshot_frame_2"
                            description: Translation.tr("Screen snipping and Google Lens")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "select_window"
                                text: Translation.tr("Hint windows")
                                checked: ShellSettings.regionTargetWindows
                                onToggled: (value) => ShellSettings.setRegionTargetWindows(value)
                            }
                            SettingsSwitchRow {
                                icon: "layers"
                                text: Translation.tr("Hint layers")
                                checked: ShellSettings.regionTargetLayers
                                onToggled: (value) => ShellSettings.setRegionTargetLayers(value)
                            }
                            SettingsSwitchRow {
                                icon: "nearby"
                                text: Translation.tr("Hint content")
                                description: Translation.tr("Images or contained parts of the screen, detected locally without AI")
                                checked: ShellSettings.regionTargetContent
                                onToggled: (value) => ShellSettings.setRegionTargetContent(value)
                            }
                            SettingsChoiceRow {
                                icon: "image_search"
                                text: Translation.tr("Google Lens")
                                options: [
                                    { value: false, label: Translation.tr("Rectangle"), icon: "activity_zone" },
                                    { value: true, label: Translation.tr("Circle to Search"), icon: "gesture" }
                                ]
                                currentValue: ShellSettings.regionSearchUseCircleSelection
                                onSelected: (value) => ShellSettings.setRegionSearchUseCircleSelection(Boolean(value))
                            }
                            SettingsSwitchRow {
                                icon: "point_scan"
                                text: Translation.tr("Show aim lines")
                                description: Translation.tr("For rectangular selection")
                                checked: ShellSettings.regionShowAimLines
                                onToggled: (value) => ShellSettings.setRegionShowAimLines(value)
                            }
                            SettingsNumberRow {
                                icon: "eraser_size_3"
                                text: Translation.tr("Circle stroke width")
                                value: ShellSettings.regionCircleStrokeWidth
                                from: 1
                                to: 20
                                unit: " px"
                                onEdited: (value) => ShellSettings.setRegionCircleStrokeWidth(value)
                            }
                            SettingsNumberRow {
                                icon: "screenshot_frame_2"
                                text: Translation.tr("Circle padding")
                                value: ShellSettings.regionCirclePadding
                                from: 0
                                to: 100
                                stepSize: 5
                                unit: " px"
                                onEdited: (value) => ShellSettings.setRegionCirclePadding(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Sidebars")
                            icon: "side_navigation"
                            description: Translation.tr("Quick toggles, sliders and corner opening")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "memory"
                                text: Translation.tr("Keep right sidebar loaded")
                                description: Translation.tr("Opens faster, for around 15 MB of memory")
                                checked: ShellSettings.sidebarKeepLoaded
                                onToggled: (value) => ShellSettings.setSidebarKeepLoaded(value)
                            }
                            SettingsSwitchRow {
                                icon: "translate"
                                text: Translation.tr("Enable translator")
                                checked: ShellSettings.sidebarTranslatorEnable
                                onToggled: (value) => ShellSettings.setSidebarTranslatorEnable(value)
                            }
                            SettingsChoiceRow {
                                icon: "action_key"
                                text: Translation.tr("Quick toggles")
                                options: [
                                    { value: "classic", label: Translation.tr("Classic"), icon: "password_2" },
                                    { value: "android", label: Translation.tr("Android"), icon: "action_key" }
                                ]
                                currentValue: ShellSettings.sidebarQuickTogglesStyle
                                onSelected: (value) => ShellSettings.setSidebarQuickTogglesStyle(String(value))
                            }
                            SettingsNumberRow {
                                icon: "splitscreen_left"
                                text: Translation.tr("Quick toggle columns")
                                description: Translation.tr("For the Android style")
                                available: ShellSettings.sidebarQuickTogglesStyle === "android"
                                value: ShellSettings.sidebarQuickTogglesColumns
                                from: 1
                                to: 8
                                onEdited: (value) => ShellSettings.setSidebarQuickTogglesColumns(value)
                            }
                            SettingsSwitchRow {
                                icon: "tune"
                                text: Translation.tr("Show sliders")
                                checked: ShellSettings.sidebarQuickSlidersEnable
                                onToggled: (value) => ShellSettings.setSidebarQuickSlidersEnable(value)
                            }
                            SettingsSwitchRow {
                                icon: "brightness_6"
                                text: Translation.tr("Brightness slider")
                                available: ShellSettings.sidebarQuickSlidersEnable
                                checked: ShellSettings.sidebarQuickSlidersShowBrightness
                                onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowBrightness(value)
                            }
                            SettingsSwitchRow {
                                icon: "volume_up"
                                text: Translation.tr("Volume slider")
                                available: ShellSettings.sidebarQuickSlidersEnable
                                checked: ShellSettings.sidebarQuickSlidersShowVolume
                                onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowVolume(value)
                            }
                            SettingsSwitchRow {
                                icon: "mic"
                                text: Translation.tr("Microphone slider")
                                available: ShellSettings.sidebarQuickSlidersEnable
                                checked: ShellSettings.sidebarQuickSlidersShowMic
                                onToggled: (value) => ShellSettings.setSidebarQuickSlidersShowMic(value)
                            }
                            SettingsSwitchRow {
                                icon: "left_click"
                                text: Translation.tr("Open from screen corners")
                                description: Translation.tr("By clicking or hovering them, for any bar position")
                                checked: ShellSettings.cornerOpenEnable
                                onToggled: (value) => ShellSettings.setCornerOpenEnable(value)
                            }
                            SettingsSwitchRow {
                                icon: "highlight_mouse_cursor"
                                text: Translation.tr("Hover to trigger")
                                description: Translation.tr("When off, you'll have to click")
                                available: ShellSettings.cornerOpenEnable
                                checked: ShellSettings.cornerOpenClickless
                                onToggled: (value) => ShellSettings.setCornerOpenClickless(value)
                            }
                            SettingsSwitchRow {
                                icon: "arrow_cool_down"
                                text: Translation.tr("Hover at the absolute corner")
                                description: Translation.tr("Leaves the remaining area for volume and brightness scroll")
                                available: ShellSettings.cornerOpenEnable
                                    && !ShellSettings.cornerOpenClickless
                                checked: ShellSettings.cornerOpenClicklessCornerEnd
                                onToggled: (value) => ShellSettings.setCornerOpenClicklessCornerEnd(value)
                            }
                            SettingsNumberRow {
                                icon: "arrow_cool_down"
                                text: Translation.tr("Vertical offset")
                                available: ShellSettings.cornerOpenEnable
                                value: ShellSettings.cornerOpenClicklessCornerVerticalOffset
                                from: 0
                                to: 20
                                unit: " px"
                                onEdited: (value) => ShellSettings.setCornerOpenClicklessCornerVerticalOffset(value)
                            }
                            SettingsSwitchRow {
                                icon: "vertical_align_bottom"
                                text: Translation.tr("Place at bottom")
                                available: ShellSettings.cornerOpenEnable
                                checked: ShellSettings.cornerOpenBottom
                                onToggled: (value) => ShellSettings.setCornerOpenBottom(value)
                            }
                            SettingsSwitchRow {
                                icon: "unfold_more_double"
                                text: Translation.tr("Value scroll")
                                description: Translation.tr("Brightness and volume")
                                available: ShellSettings.cornerOpenEnable
                                checked: ShellSettings.cornerOpenValueScroll
                                onToggled: (value) => ShellSettings.setCornerOpenValueScroll(value)
                            }
                            SettingsSwitchRow {
                                icon: "visibility"
                                text: Translation.tr("Visualize region")
                                available: ShellSettings.cornerOpenEnable
                                checked: ShellSettings.cornerOpenVisualize
                                onToggled: (value) => ShellSettings.setCornerOpenVisualize(value)
                            }
                            SettingsNumberRow {
                                icon: "arrow_range"
                                text: Translation.tr("Region width")
                                available: ShellSettings.cornerOpenEnable
                                value: ShellSettings.cornerOpenRegionWidth
                                from: 1
                                to: 300
                                unit: " px"
                                onEdited: (value) => ShellSettings.setCornerOpenRegionWidth(value)
                            }
                            SettingsNumberRow {
                                icon: "height"
                                text: Translation.tr("Region height")
                                available: ShellSettings.cornerOpenEnable
                                value: ShellSettings.cornerOpenRegionHeight
                                from: 1
                                to: 300
                                unit: " px"
                                onEdited: (value) => ShellSettings.setCornerOpenRegionHeight(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Overview")
                            icon: "overview_key"
                            description: Translation.tr("Grid size and order")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "visibility"
                                text: Translation.tr("Show overview")
                                description: root.overviewHint
                                checked: ShellSettings.overviewEnable
                                onToggled: (value) => ShellSettings.setOverviewEnable(value)
                            }
                            SettingsSwitchRow {
                                icon: "center_focus_strong"
                                text: Translation.tr("Center icons")
                                checked: ShellSettings.overviewCenterIcons
                                onToggled: (value) => ShellSettings.setOverviewCenterIcons(value)
                            }
                            SettingsNumberRow {
                                icon: "loupe"
                                text: Translation.tr("Scale")
                                value: Math.round(ShellSettings.overviewScale * 100)
                                from: 1
                                to: 100
                                unit: "%"
                                onEdited: (value) => ShellSettings.setOverviewScale(value / 100)
                            }
                            SettingsNumberRow {
                                icon: "splitscreen_bottom"
                                text: Translation.tr("Rows")
                                value: ShellSettings.overviewRows
                                from: 1
                                to: 20
                                onEdited: (value) => ShellSettings.setOverviewRows(value)
                            }
                            SettingsNumberRow {
                                icon: "splitscreen_right"
                                text: Translation.tr("Columns")
                                value: ShellSettings.overviewColumns
                                from: 1
                                to: 20
                                onEdited: (value) => ShellSettings.setOverviewColumns(value)
                            }
                            SettingsChoiceRow {
                                icon: "swap_horiz"
                                text: Translation.tr("Horizontal order")
                                options: [
                                    { value: false, label: Translation.tr("Left to right"), icon: "arrow_forward" },
                                    { value: true, label: Translation.tr("Right to left"), icon: "arrow_back" }
                                ]
                                currentValue: ShellSettings.overviewOrderRightLeft
                                onSelected: (value) => ShellSettings.setOverviewOrderRightLeft(Boolean(value))
                            }
                            SettingsChoiceRow {
                                icon: "swap_vert"
                                text: Translation.tr("Vertical order")
                                options: [
                                    { value: false, label: Translation.tr("Top-down"), icon: "arrow_downward" },
                                    { value: true, label: Translation.tr("Bottom-up"), icon: "arrow_upward" }
                                ]
                                currentValue: ShellSettings.overviewOrderBottomUp
                                onSelected: (value) => ShellSettings.setOverviewOrderBottomUp(Boolean(value))
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Wallpaper selector")
                            icon: "wallpaper_slideshow"
                            description: Translation.tr("Built-in or system file picker")
                            foldable: true

                            SettingsSwitchRow {
                                icon: "open_in_new"
                                text: Translation.tr("Use system file picker")
                                checked: ShellSettings.wallpaperSelectorUseSystemFileDialog
                                onToggled: (value) => ShellSettings.setWallpaperSelectorUseSystemFileDialog(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Fonts")
                            icon: "text_format"
                            description: Translation.tr("Seven font families")
                            foldable: true

                            SettingsSelectRow {
                                icon: "font_download"
                                text: Translation.tr("Main")
                                description: Translation.tr("General UI text")
                                options: root.fontOptionsFor(ShellSettings.fontMainFamily)
                                value: ShellSettings.fontMainFamily
                                onSelected: (value) => ShellSettings.setFontFamily("main", String(value))
                            }
                            SettingsSelectRow {
                                icon: "123"
                                text: Translation.tr("Numbers")
                                options: root.fontOptionsFor(ShellSettings.fontNumbersFamily)
                                value: ShellSettings.fontNumbersFamily
                                onSelected: (value) => ShellSettings.setFontFamily("numbers", String(value))
                            }
                            SettingsSelectRow {
                                icon: "title"
                                text: Translation.tr("Title")
                                description: Translation.tr("Headings and titles")
                                options: root.fontOptionsFor(ShellSettings.fontTitleFamily)
                                value: ShellSettings.fontTitleFamily
                                onSelected: (value) => ShellSettings.setFontFamily("title", String(value))
                            }
                            SettingsSelectRow {
                                icon: "code"
                                text: Translation.tr("Monospace")
                                description: Translation.tr("Code and terminal")
                                options: root.fontOptionsFor(ShellSettings.fontMonospaceFamily)
                                value: ShellSettings.fontMonospaceFamily
                                onSelected: (value) => ShellSettings.setFontFamily("monospace", String(value))
                            }
                            SettingsSelectRow {
                                icon: "terminal"
                                text: Translation.tr("Nerd font icons")
                                options: root.fontOptionsFor(ShellSettings.fontIconNerdFamily)
                                value: ShellSettings.fontIconNerdFamily
                                onSelected: (value) => ShellSettings.setFontFamily("iconNerd", String(value))
                            }
                            SettingsSelectRow {
                                icon: "menu_book"
                                text: Translation.tr("Reading")
                                description: Translation.tr("Large blocks of text")
                                options: root.fontOptionsFor(ShellSettings.fontReadingFamily)
                                value: ShellSettings.fontReadingFamily
                                onSelected: (value) => ShellSettings.setFontFamily("reading", String(value))
                            }
                            SettingsSelectRow {
                                icon: "brush"
                                text: Translation.tr("Expressive")
                                description: Translation.tr("Decorative text")
                                options: root.fontOptionsFor(ShellSettings.fontExpressiveFamily)
                                value: ShellSettings.fontExpressiveFamily
                                onSelected: (value) => ShellSettings.setFontFamily("expressive", String(value))
                            }
                        }
                    }

                    SettingsPage {
                        id: servicesPage
                        category: root.categoryIndex[9]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("AI")

                            SettingsTextRow {
                                icon: "neurology"
                                text: Translation.tr("System prompt")
                                multiline: true
                                placeholder: Translation.tr("System prompt")
                                value: ShellSettings.aiSystemPrompt
                                onEdited: (value) => ShellSettings.setAiSystemPrompt(value)
                            }
                        }

                        SettingsGroup {
                            id: searchGroup
                            title: Translation.tr("Search")

                            SettingsSwitchRow {
                                icon: "spellcheck"
                                text: Translation.tr("Typo-tolerant matching")
                                description: Translation.tr("Levenshtein distance instead of fuzzy. Might not work with acronyms")
                                checked: ShellSettings.searchSloppy
                                onToggled: (value) => ShellSettings.setSearchSloppy(value)
                            }
                            SettingsTextRow {
                                icon: "bolt"
                                text: Translation.tr("Action prefix")
                                compact: true
                                value: ShellSettings.searchPrefixAction
                                onEdited: (value) => ShellSettings.setSearchPrefix("action", value)
                            }
                            SettingsTextRow {
                                icon: "content_paste"
                                text: Translation.tr("Clipboard prefix")
                                compact: true
                                value: ShellSettings.searchPrefixClipboard
                                onEdited: (value) => ShellSettings.setSearchPrefix("clipboard", value)
                            }
                            SettingsTextRow {
                                icon: "mood"
                                text: Translation.tr("Emoji prefix")
                                compact: true
                                value: ShellSettings.searchPrefixEmojis
                                onEdited: (value) => ShellSettings.setSearchPrefix("emojis", value)
                            }
                            SettingsTextRow {
                                icon: "calculate"
                                text: Translation.tr("Math prefix")
                                compact: true
                                value: ShellSettings.searchPrefixMath
                                onEdited: (value) => ShellSettings.setSearchPrefix("math", value)
                            }
                            SettingsTextRow {
                                icon: "terminal"
                                text: Translation.tr("Shell command prefix")
                                compact: true
                                value: ShellSettings.searchPrefixShellCommand
                                onEdited: (value) => ShellSettings.setSearchPrefix("shellCommand", value)
                            }
                            SettingsTextRow {
                                icon: "travel_explore"
                                text: Translation.tr("Web search prefix")
                                compact: true
                                value: ShellSettings.searchPrefixWebSearch
                                onEdited: (value) => ShellSettings.setSearchPrefix("webSearch", value)
                            }
                            SettingsTextRow {
                                icon: "link"
                                text: Translation.tr("Web search base URL")
                                value: ShellSettings.searchEngineBaseUrl
                                onEdited: (value) => ShellSettings.setSearchEngineBaseUrl(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Weather")

                            SettingsSwitchRow {
                                icon: "assistant_navigation"
                                text: Translation.tr("GPS based location")
                                checked: ShellSettings.weatherEnableGPS
                                onToggled: (value) => ShellSettings.setWeatherEnableGPS(value)
                            }
                            SettingsTextRow {
                                icon: "location_city"
                                text: Translation.tr("City name")
                                placeholder: Translation.tr("City name")
                                value: ShellSettings.weatherCity
                                onEdited: (value) => ShellSettings.setWeatherCity(value)
                            }
                            SettingsSwitchRow {
                                icon: "thermometer"
                                text: Translation.tr("Fahrenheit")
                                description: Translation.tr("May take a few seconds to update")
                                checked: ShellSettings.weatherUseUSCS
                                onToggled: (value) => ShellSettings.setWeatherUseUSCS(value)
                            }
                            SettingsNumberRow {
                                icon: "av_timer"
                                text: Translation.tr("Weather polling interval")
                                value: ShellSettings.weatherFetchInterval
                                from: 5
                                to: 50
                                stepSize: 5
                                unit: " min"
                                onEdited: (value) => ShellSettings.setWeatherFetchInterval(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Save paths")

                            SettingsTextRow {
                                icon: "videocam"
                                text: Translation.tr("Video recordings")
                                value: ShellSettings.screenRecordSavePath
                                onEdited: (value) => ShellSettings.setScreenRecordSavePath(value)
                            }
                            SettingsTextRow {
                                icon: "screenshot_region"
                                text: Translation.tr("Screenshots")
                                placeholder: Translation.tr("Leave empty to just copy")
                                value: ShellSettings.screenSnipSavePath
                                onEdited: (value) => ShellSettings.setScreenSnipSavePath(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("System")

                            SettingsNumberRow {
                                icon: "av_timer"
                                text: Translation.tr("Resource polling interval")
                                value: ShellSettings.resourcesUpdateInterval
                                from: 100
                                to: 10000
                                stepSize: 100
                                unit: " ms"
                                onEdited: (value) => ShellSettings.setResourcesUpdateInterval(value)
                            }
                            SettingsTextRow {
                                icon: "cell_tower"
                                text: Translation.tr("User agent")
                                description: Translation.tr("For services that require it")
                                value: ShellSettings.networkingUserAgent
                                onEdited: (value) => ShellSettings.setNetworkingUserAgent(value)
                            }
                        }
                    }

                    SettingsPage {
                        id: advancedPage
                        category: root.categoryIndex[10]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("Color generation")

                            SettingsSwitchRow {
                                icon: "hardware"
                                text: Translation.tr("Shell and utilities")
                                checked: ShellSettings.enableAppsAndShell
                                onToggled: (value) => ShellSettings.setEnableAppsAndShell(value)
                            }
                            SettingsSwitchRow {
                                icon: "terminal"
                                text: Translation.tr("Terminal")
                                available: ShellSettings.enableAppsAndShell
                                checked: ShellSettings.enableTerminal
                                onToggled: (value) => ShellSettings.setEnableTerminal(value)
                            }
                            SettingsSwitchRow {
                                icon: "dark_mode"
                                text: Translation.tr("Force dark mode in terminal")
                                available: ShellSettings.enableAppsAndShell && ShellSettings.enableTerminal
                                checked: ShellSettings.terminalForceDark
                                onToggled: (value) => ShellSettings.setTerminalForceDark(value)
                            }
                        }

                        SettingsGroup {
                            title: Translation.tr("Terminal colors")

                            SettingsSliderRow {
                                icon: "invert_colors"
                                text: Translation.tr("Harmony")
                                available: ShellSettings.enableAppsAndShell && ShellSettings.enableTerminal
                                value: ShellSettings.terminalHarmony * 100
                                from: 0
                                to: 100
                                stepSize: 10
                                unit: "%"
                                onMoved: (value) => ShellSettings.setTerminalHarmony(value / 100)
                            }
                            SettingsSliderRow {
                                icon: "gradient"
                                text: Translation.tr("Harmonize threshold")
                                available: ShellSettings.enableAppsAndShell && ShellSettings.enableTerminal
                                value: ShellSettings.terminalHarmonizeThreshold
                                from: 0
                                to: 100
                                stepSize: 10
                                onMoved: (value) => ShellSettings.setTerminalHarmonizeThreshold(value)
                            }
                            SettingsSliderRow {
                                icon: "format_color_text"
                                text: Translation.tr("Foreground boost")
                                available: ShellSettings.enableAppsAndShell && ShellSettings.enableTerminal
                                value: ShellSettings.terminalFgBoost * 100
                                from: 0
                                to: 100
                                stepSize: 10
                                unit: "%"
                                onMoved: (value) => ShellSettings.setTerminalFgBoost(value / 100)
                            }
                        }
                    }

                    SettingsPage {
                        id: aboutPage
                        category: root.categoryIndex[11]
                        currentKey: root.pageKey
                        query: root.query
                        onOpenRequested: (group) => root.openGroup(pageKey, group)

                        SettingsGroup {
                            title: Translation.tr("This computer")
                            preview: AboutHero {}

                            SettingsInfoRow {
                                icon: "deployed_code"
                                text: Translation.tr("Operating system")
                                value: root.about.os || ""
                            }
                            SettingsInfoRow {
                                icon: "settings_ethernet"
                                text: Translation.tr("Kernel")
                                value: root.about.kernel || ""
                            }
                            SettingsInfoRow {
                                icon: "badge"
                                text: Translation.tr("Hostname")
                                value: root.about.hostname || ""
                            }
                            SettingsInfoRow {
                                icon: "laptop_chromebook"
                                text: Translation.tr("Hardware")
                                value: ((root.about.vendor || "") + " " + (root.about.product || "")).trim()
                            }
                            SettingsInfoRow {
                                icon: "memory"
                                text: Translation.tr("Processor")
                                value: root.about.cpu || ""
                            }
                            SettingsInfoRow {
                                icon: "monitor"
                                text: Translation.tr("Graphics")
                                value: root.about.graphics || ""
                            }
                            SettingsInfoRow {
                                icon: "memory_alt"
                                text: Translation.tr("Memory")
                                value: root.about.memory || ""
                            }
                        }
                    }
                        }
                    }

                    Rectangle {
                        id: snackbar
                        property string text: ""
                        property bool isError: false

                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 20
                        width: Math.min(parent.width - 48, snackbarText.implicitWidth + 40)
                        height: snackbarText.implicitHeight + 28
                        radius: Tokens.settingsFieldRadius
                        color: isError ? Theme.c.colErrorContainer : Theme.c.colTooltip
                        opacity: snackbarTimer.running ? 1 : 0
                        visible: opacity > 0

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }

                        StyledText {
                            id: snackbarText
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: snackbar.text
                            color: snackbar.isError
                                ? Theme.c.colOnErrorContainer : Theme.c.colOnTooltip
                        }
                    }
                }
            }
        }

        ImagePickerDialog {
            id: imagePicker
            anchors.fill: parent
        }

        // For actions that lose data: Forget on the Connections page.
        WindowDialog {
            id: confirmDialog
            property var accept: null

            function ask(question, details, callback) {
                title = question
                text = details
                accept = callback
                show = true
            }

            anchors.fill: parent
            centered: true
            danger: true
            icon: "delete"
            onDismiss: show = false

            actions: [
                DialogButton {
                    variant: "tonal"
                    buttonText: Translation.tr("Cancel")
                    onClicked: confirmDialog.show = false
                },
                DialogButton {
                    variant: "filled"
                    danger: true
                    buttonText: Translation.tr("Forget")
                    onClicked: {
                        confirmDialog.show = false
                        confirmDialog.accept()
                    }
                }
            ]
        }
    }

    component PageTitle: RowLayout {
        id: pageTitle
        property string icon: ""
        property real iconRotation: 0
        property string text: ""
        property int sides: 9

        Layout.fillWidth: true
        spacing: 18

        Item {
            implicitWidth: Tokens.settingsTitleShapeSize
            implicitHeight: Tokens.settingsTitleShapeSize

            MaterialCookie {
                anchors.fill: parent
                sides: pageTitle.sides
                color: Theme.c.colPrimaryContainer
            }
            Icon {
                anchors.centerIn: parent
                name: pageTitle.icon
                rotation: pageTitle.iconRotation
                size: 30
                fill: 1
                color: Theme.c.colOnPrimaryContainer
            }
        }
        StyledText {
            Layout.fillWidth: true
            text: pageTitle.text
            elide: Text.ElideRight
            color: Theme.c.colOnSurface
            font.family: Tokens.fontTitle
            font.pixelSize: Theme.fs(Tokens.settingsTitleSize)
            font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 108, "ROND": 100 })
        }
    }

    component NoResults: Rectangle {
        id: noResults
        property string query: ""

        signal clearRequested()

        Layout.fillWidth: true
        implicitHeight: noResultsColumn.implicitHeight + 80
        radius: Tokens.settingsHeroRadius
        color: Theme.c.colSettingsRow

        ColumnLayout {
            id: noResultsColumn
            anchors {
                left: parent.left
                right: parent.right
                margins: 24
                verticalCenter: parent.verticalCenter
            }
            spacing: 16

            MaterialCookie {
                Layout.alignment: Qt.AlignHCenter
                implicitSize: 112
                sides: 9
                color: Theme.c.colSecondaryContainer

                Icon {
                    anchors.centerIn: parent
                    name: "search_off"
                    size: 48
                    color: Theme.c.colOnSecondaryContainer
                }
            }
            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: Translation.tr("Nothing matches") + " \u201c" + noResults.query + "\u201d"
                color: Theme.c.colOnSurface
                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
            }
            SettingsButton {
                Layout.alignment: Qt.AlignHCenter
                text: Translation.tr("Clear search")
                onClicked: noResults.clearRequested()
            }
        }
    }

    component WallpaperHero: RowLayout {
        width: parent ? parent.width : 0
        height: Tokens.settingsHeroHeight
        spacing: 8

        Rectangle {
            id: wallpaperCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 155
            radius: Tokens.settingsHeroRadius
            color: Theme.c.colSettingsRow

            Image {
                id: wallpaperPreview
                anchors.fill: parent
                visible: ShellSettings.wallpaper !== ""
                source: ShellSettings.wallpaper !== ""
                    ? encodeURI("file://" + ShellSettings.wallpaper) : ""
                sourceSize.width: 840
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: wallpaperPreview.width
                        height: wallpaperPreview.height
                        radius: Tokens.settingsHeroRadius
                    }
                }
            }
            SettingsButton {
                id: wallpaperButton
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 12
                icon: "wallpaper"
                text: Translation.tr("Change wallpaper")
                onClicked: Quickshell.execDetached(
                    ["qs", "-c", "shell", "ipc", "call", "shell", "open", "wallpaper"])
            }
            Rectangle {
                visible: x > wallpaperButton.x + wallpaperButton.width + 8
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: wallpaperButton.verticalCenter
                width: wallpaperKeys.implicitWidth + 24
                height: 32
                radius: 12
                color: Theme.c.colSettingsCard

                StyledText {
                    id: wallpaperKeys
                    anchors.centerIn: parent
                    text: "Super + Shift + W"
                    color: Theme.c.colOnSurface
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 100
            spacing: 8

            LightDarkButton { dark: false }
            LightDarkButton { dark: true }
        }
    }

    component LightDarkButton: MorphButton {
        id: ldButton

        property bool dark: true
        readonly property bool selected: Theme.isDark === dark

        Layout.fillWidth: true
        Layout.fillHeight: true
        leftRadius: selected ? Tokens.settingsHeroRadius : height / 2
        color: selected ? Theme.c.colPrimary : Theme.c.colSettingsRow
        contentColor: selected ? Theme.c.colOnPrimary : Theme.c.colOnSurface
        onClicked: ShellState.setDark(dark)

        Row {
            anchors.centerIn: parent
            spacing: 12

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: ldButton.dark ? "dark_mode" : "light_mode"
                size: 32
                fill: ldButton.selected ? 1 : 0
                color: ldButton.contentColor
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: ldButton.dark ? Translation.tr("Dark") : Translation.tr("Light")
                color: ldButton.contentColor
                font.pixelSize: Theme.fs(18)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
            }
        }
    }

    component AboutHero: Rectangle {
        width: parent ? parent.width : 0
        height: 168
        radius: Tokens.settingsHeroRadius
        color: Theme.c.colPrimaryContainer

        RowLayout {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 24

            MaterialCookie {
                implicitSize: 112
                sides: 9
                color: Theme.c.colPrimary

                BundledIcon {
                    anchors.centerIn: parent
                    name: Icons.logoName("distro")
                    fallback: Icons.distroIcon
                    size: 60
                    color: Theme.c.colOnPrimary
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "my-arch-linux"
                    color: Theme.c.colOnPrimaryContainer
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(28)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: Translation.tr("Reproducible Arch Linux + Hyprland setup")
                    color: Theme.c.colOnPrimaryContainer
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                }
            }
        }
    }
}
