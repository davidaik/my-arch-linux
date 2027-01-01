pragma Singleton

// ShellState — shared state of the Quickshell shell (SHELL-2, SHELL-3, SHELL-4,
// NOTIF-3/4/6, BAR-12/13, D-71, D-114).
//
// One open bar panel at a time (`panel`) and one full-screen overlay at a time
// (`overlay`); notification history and unread count; Do Not Disturb; the
// current bar style (floating pill default, solid full-width selectable in the
// settings UI — D-20). Surfaces read this singleton so live changes propagate.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

Singleton {
    id: root

    // Open bar panel: "" | control | wifi | bluetooth | audio | display | tray |
    // notifications (calendar + notifications, DateTimePanel — D-311)
    property string panel: ""
    property var panelScreen: null
    // Screen-space X of the bar button that opened the panel (panel anchoring,
    // SHELL-2/SHELL-3)
    property real panelAnchorX: 0
    // True while a panel body needs the keyboard (the Wi-Fi password prompt —
    // WIFI-3, D-127). Panels otherwise never take keyboard focus (SHELL-2).
    property bool panelKeyboardFocus: false

    // Open full-screen overlay: "" | launcher | overview | cheatsheet |
    // clipboard | wallpaper | translation | record (Phase 7) |
    // session (session screen — SESS-1, D-181). The settings UI is a
    // standalone window (`settings.qml`, D-202), not an overlay.
    property string overlay: ""

    // Left sidebar (SETTINGS-2, D-205 — dots sidebarLeft; toggled by
    // Super+A/left screen corners like dots).
    property bool sidebarLeftOpen: false
    property var sidebarLeftScreen: null

    function toggleSidebarLeft(screen) {
        if (sidebarLeftOpen) {
            sidebarLeftOpen = false
            return
        }
        overlay = ""
        panel = ""
        dockMenu = ""
        closePanel()
        sidebarLeftScreen = screen || activeScreen
        sidebarLeftOpen = true
    }
    function openSidebarLeft(screen) {
        overlay = ""
        panel = ""
        dockMenu = ""
        closePanel()
        sidebarLeftScreen = screen || activeScreen
        sidebarLeftOpen = true
    }
    function closeSidebarLeft() {
        sidebarLeftOpen = false
    }

    // Dock right-click menu (DOCK-4, Phase 8, D-147): key of the dock app whose
    // context menu is open, or "". Esc closes it with the other shell surfaces
    // through closeAll().
    property string dockMenu: ""

    // Battery tooltip on hover of the bar's battery indicator (BAR-11,
    // POWER-4, D-178). BatteryProfile reports the indicator's screen-space
    // centre and screen so BatteryTooltip opens on the right monitor.
    property bool batteryTooltipOpen: false

    // Super key held (SETTINGS-2, D-197 — dots GlobalStates.superDown): the
    // workspace indicator shows numbers after the configured delay. Driven by
    // the quickshell:workspaceNumber global shortcut (keybinds.lua).
    property bool superDown: false
    property real batteryTooltipAnchorX: 0
    property var batteryTooltipScreen: null

    // --- Control center extras (D-227) ---------------------------------------
    // On-screen keyboard visibility (dots GlobalStates.oskOpen): session-only.
    property bool oskOpen: false
    // Keep-awake idle inhibitor (dots Persistent.states.idle.inhibit),
    // persisted in ~/.config/quickshell-state/idle.json.
    property bool idleInhibited: false
    readonly property string idleStatePath: stateDir + "/idle.json"
    // Bottom widget group tab/collapsed state (dots Persistent.states.sidebar.
    // bottomGroup), persisted in ~/.config/quickshell-state/sidebar.json.
    property int sidebarBottomTab: 0
    property bool sidebarBottomCollapsed: false
    readonly property string sidebarStatePath: stateDir + "/sidebar.json"

    // In-shell lock screen (IDLE-2/3/4/10, Phase 11, D-180). `screenLocked`
    // drives the WlSessionLock in Lock.qml; the locked state and the hidden
    // workspace ids are persisted in ~/.config/quickshell-state/lock.json
    // keyed by the Hyprland instance signature so a shell crash/restart while
    // locked re-locks and still restores the workspaces on unlock.
    property bool screenLocked: false
    property var lockWorkspaces: ({})
    readonly property string lockStatePath: stateDir + "/lock.json"
    readonly property string hyprlandInstance: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "")
    // Previous Hyprland instance signature persisted in
    // ~/.config/quickshell-state/instance (dots Persistent.isNewHyprlandInstance):
    // Lock.qml's lock.launchOnStartup only locks when the shell starts in a
    // new Hyprland instance, not on a shell restart within the same one.
    property string savedHyprlandInstance: ""
    property bool instanceStateLoaded: false
    readonly property bool isNewHyprlandInstance: instanceStateLoaded
        && hyprlandInstance !== "" && savedHyprlandInstance !== hyprlandInstance
    readonly property string instanceStatePath: stateDir + "/instance"
    signal lockRequested()

    // Screen recording state from ~/.config/quickshell-state/recording.json
    // (REC-2, D-133)
    property bool recording: false
    property string recordingMode: ""
    property bool recordingAudio: false
    property string recordingPath: ""
    property real recordingStarted: 0

    // Translation overlay content from ~/.config/quickshell-state/translation.json
    // (OCR-2, D-132)
    property string translationText: ""
    property string translationTarget: ""
    property string translationSource: ""

    // Notification history (newest first) with unread count (BAR-12) and DND
    // state (NOTIF-4); history is recorded even while DND or fullscreen
    // suppresses popups (D-41, D-71, NOTIF-6).
    property var history: []
    property int unread: 0
    property bool dnd: false

    // Bar corner style (D-20, D-170, dots-hyprland): "hug" (default — full
    // width, rounded inner corners), "float" (inset with a border) or "plain"
    // (full-width square). `barFloating` is kept as a read-only convenience.
    property string barStyle: Tokens.barDefaultStyle
    readonly property bool barFloating: barStyle === Tokens.barStyleFloat
    // Bar edge (SETTINGS-2, D-195): top (default, BAR-1), bottom, left or right
    // (left/right use the vertical layout).
    property string barPosition: Tokens.barDefaultPosition

    signal notificationArrived(var entry, bool showPopup)
    signal osdRequested(string kind)
    // Message-only OSD (e.g. audio protection warnings, D-196).
    signal osdMessageRequested(string title, string text)
    // Emitted whenever an entry leaves history (dismissEntry); the notification
    // popups listen to it so a dismissed notification — e.g. the battery
    // warning after the charger is connected (POWER-6, D-167) — closes its
    // popup too (critical popups never time out, NOTIF-2).
    signal entryDismissed(var entry)

    readonly property string home: String(Quickshell.env("HOME") || "")
    // Runtime state lives beside the stowed config (not inside it) so writing
    // DND/bar style/theme never touches the repo checkout.
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string dndPath: stateDir + "/dnd"
    readonly property string shellConfigPath: stateDir + "/shell.json"

    // Active monitor's screen (SHELL-3: overlays and popups open on the monitor
    // whose bar was used / that has focus).
    readonly property var focusedMonitor: Hyprland.focusedMonitor
    readonly property var activeScreen: {
        var fm = Hyprland.focusedMonitor
        var screens = Quickshell.screens
        if (screens.length === 0)
            return null
        if (fm) {
            for (var i = 0; i < screens.length; i++) {
                if (String(screens[i].name) === String(fm.name))
                    return screens[i]
            }
        }
        return screens[0]
    }

    readonly property bool activeFullscreen: {
        var ws = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    function monitorFullscreen(screen) {
        var mon = screen ? Hyprland.monitorFor(screen) : null
        var ws = mon ? mon.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    // --- Hyprland dispatchers (BAR-2, OV-2, D-123) ---------------------------
    // Hyprland 0.57 evaluates `dispatch <arg>` as Lua (`hl.dispatch(<arg>)`)
    // when the config is Lua (D-95), so the old hyprlang strings
    // ("workspace 2", "focusmonitor NAME", "focuswindow address:...") are
    // rejected there. Use the Lua dispatcher expressions with a legacy fallback
    // for a hyprlang config.

    function luaString(text) {
        return '"' + String(text).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"'
    }

    function focusMonitor(name) {
        if (!name)
            return
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ monitor = " + luaString(name) + " })")
        else
            Hyprland.dispatch("focusmonitor " + name)
    }

    function focusWorkspace(id) {
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + Number(id) + " })")
        else
            Hyprland.dispatch("workspace " + id)
    }

    // Relative workspace focus for the bar workspace wheel (dots behaviour).
    function focusWorkspaceRelative(delta) {
        var step = Number(delta) < 0 ? "r-1" : "r+1"
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + luaString(step) + " })")
        else
            Hyprland.dispatch("workspace " + step)
    }

    function focusWindow(address) {
        var addr = String(address || "")
        if (addr === "")
            return
        // Quickshell reports the Hyprland address without the 0x prefix while
        // Hyprland's window selector matches "0x<hex>" exactly.
        if (addr.indexOf("0x") !== 0)
            addr = "0x" + addr
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ window = " + luaString("address:" + addr) + " })")
        else
            Hyprland.dispatch("focuswindow address:" + addr)
    }

    // --- Panels (SHELL-2) ---------------------------------------------------

    function togglePanel(name, screen, anchorX) {
        if (panel === name) {
            closePanel()
            return
        }
        overlay = ""
        dockMenu = ""
        panelKeyboardFocus = false
        panelScreen = screen || activeScreen
        panelAnchorX = anchorX === undefined ? 0 : anchorX
        panel = name
        if (name === "notifications")
            unread = 0
    }

    function closePanel() {
        panelKeyboardFocus = false
        panel = ""
    }

    // --- Overlays -----------------------------------------------------------

    function toggleOverlay(name) {
        var next = overlay === name ? "" : name
        panel = ""
        dockMenu = ""
        panelKeyboardFocus = false
        overlay = next
    }

    // Open an overlay unconditionally (ocr.sh shows the translation result
    // without closing it if it is already open — OCR-2, D-132)
    function openOverlay(name) {
        if (!name)
            return
        panel = ""
        dockMenu = ""
        panelKeyboardFocus = false
        overlay = String(name)
    }

    // --- Battery tooltip (BAR-11, POWER-4, D-178) ---------------------------

    function showBatteryTooltip(anchorX, screen) {
        batteryTooltipAnchorX = anchorX
        batteryTooltipScreen = screen || activeScreen
        batteryTooltipOpen = true
    }

    function hideBatteryTooltip() {
        batteryTooltipOpen = false
    }

    // --- Control center extras (D-227) ---------------------------------------

    function setIdleInhibited(value) {
        var next = !!value
        if (idleInhibited === next)
            return
        idleInhibited = next
        idleStateFile.setText(JSON.stringify({ inhibit: next }) + "\n")
    }

    function toggleIdleInhibited() {
        setIdleInhibited(!idleInhibited)
    }

    function loadIdleState(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (parsed && typeof parsed === "object")
            idleInhibited = !!parsed.inhibit
    }

    function writeSidebarState() {
        sidebarStateFile.setText(JSON.stringify({
            bottomTab: sidebarBottomTab,
            bottomCollapsed: sidebarBottomCollapsed
        }) + "\n")
    }

    function setSidebarBottomTab(index) {
        var next = Math.max(0, Math.min(1, Math.round(Number(index) || 0)))
        if (sidebarBottomTab === next)
            return
        sidebarBottomTab = next
        writeSidebarState()
    }

    function setSidebarBottomCollapsed(value) {
        var next = !!value
        if (sidebarBottomCollapsed === next)
            return
        sidebarBottomCollapsed = next
        writeSidebarState()
    }

    function loadSidebarState(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object")
            return
        sidebarBottomTab = Math.max(0,
            Math.min(1, Math.round(Number(parsed.bottomTab) || 0)))
        sidebarBottomCollapsed = !!parsed.bottomCollapsed
    }

    // --- Dock right-click menu (DOCK-4, Phase 8, D-147) ---------------------

    function setDockMenu(key) {
        dockMenu = String(key || "")
    }

    function closeDockMenu() {
        dockMenu = ""
    }

    function closeOverlay() {
        overlay = ""
    }

    function closeAll() {
        panelKeyboardFocus = false
        panel = ""
        overlay = ""
        dockMenu = ""
        sidebarLeftOpen = false
    }

    // --- Lock screen (IDLE-3, D-180) -----------------------------------------

    function requestLock() {
        if (screenLocked)
            return
        lockRequested()
    }

    function setLocked(value, workspaces) {
        var next = !!value
        if (next && workspaces !== undefined)
            lockWorkspaces = workspaces
        if (!next)
            lockWorkspaces = ({})
        screenLocked = next
        writeLockState()
    }

    function loadInstanceState(text) {
        root.savedHyprlandInstance = String(text || "").trim()
        root.instanceStateLoaded = true
        if (hyprlandInstance !== ""
            && root.savedHyprlandInstance !== hyprlandInstance)
            instanceFile.setText(hyprlandInstance + "\n")
    }

    function writeLockState() {
        var payload = "{}"
        if (screenLocked && hyprlandInstance !== "")
            payload = JSON.stringify({ instance: hyprlandInstance, workspaces: lockWorkspaces || {} }) + "\n"
        if (String(lockStateFile.text() || "") !== payload)
            lockStateFile.setText(payload)
    }

    function loadLockState(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        // Only the same Hyprland instance counts: a stale lock.json after a
        // reboot/logout must never lock the next login.
        var locked = !!(parsed && typeof parsed === "object"
            && hyprlandInstance !== ""
            && String(parsed.instance || "") === hyprlandInstance)
        if (locked) {
            if (parsed.workspaces && typeof parsed.workspaces === "object"
                && JSON.stringify(parsed.workspaces) !== JSON.stringify(lockWorkspaces))
                lockWorkspaces = parsed.workspaces
            screenLocked = true
        } else {
            screenLocked = false
            if (lockWorkspaces && Object.keys(lockWorkspaces).length > 0)
                lockWorkspaces = ({})
        }
    }

    // --- Bar style / position (BAR-1, SETTINGS-2, D-20, D-115, D-170, D-195) --

    function saveShellConfig() {
        shellConfigFile.setText(JSON.stringify({
            barStyle: barStyle,
            barPosition: barPosition
        }) + "\n")
    }

    function normalizeBarPosition(position) {
        var s = String(position || "").trim().toLowerCase()
        if (s === Tokens.barPositionTop || s === Tokens.barPositionBottom
            || s === Tokens.barPositionLeft || s === Tokens.barPositionRight)
            return s
        // Accept the dots 4-way value: bottom bit 1, vertical bit 2
        // (0 top, 2 left, 1 bottom, 3 right).
        if (s !== "") {
            var n = Number(s)
            if (isFinite(n)) {
                if (n === 1)
                    return Tokens.barPositionBottom
                if (n === 2)
                    return Tokens.barPositionLeft
                if (n === 3)
                    return Tokens.barPositionRight
            }
        }
        return Tokens.barDefaultPosition
    }

    function setBarStyle(style) {
        var next = String(style || "")
        if (next !== Tokens.barStyleFloat && next !== Tokens.barStylePlain)
            next = Tokens.barDefaultStyle
        if (barStyle === next)
            return
        barStyle = next
        saveShellConfig()
    }

    function setBarPosition(position) {
        var next = normalizeBarPosition(position)
        if (barPosition === next)
            return
        barPosition = next
        saveShellConfig()
    }

    // Legacy helper kept for older callers/tests: true selects the dots float
    // style, false the default hug style (D-170).
    function setBarFloating(value) {
        setBarStyle(!!value ? Tokens.barStyleFloat : Tokens.barDefaultStyle)
    }

    // --- Theme (THEME-3, DESIGN-16, D-131) -----------------------------------

    function setDark(value) {
        var next = !!value
        if (Theme.isDark === next)
            return
        Theme.setDark(next)
        // Let the FileView write of the theme state land before the script
        // reads it. --appearance (not --palette, D-225) re-renders the
        // active-mode templates — GTK CSS, Hyprland colours, fuzzel, KDE,
        // foot — from the cached palette files and re-applies appearance
        // without re-running matugen: a palette regeneration rewrites the
        // palette JSONs, which resets vibrancy/term roles mid-toggle and
        // makes the bar and panels visibly shift transparency before
        // settling.
        appearanceTimer.restart()
    }

    function toggleTheme() {
        setDark(!Theme.isDark)
    }

    function applyAppearance() {
        if (appearanceProc.running) {
            appearancePending = true
            return
        }
        appearanceProc.command = ["bash", home + "/.config/hypr/scripts/theme-apply.sh", "--appearance"]
        appearanceProc.running = true
    }

    // --- Screen recording (REC-2, D-133) ------------------------------------

    function toggleRecording() {
        if (recording) {
            if (!recordStopProc.running) {
                recordStopProc.command = ["bash", home + "/.config/hypr/scripts/record.sh", "stop"]
                recordStopProc.running = true
            }
            return
        }
        toggleOverlay("record")
    }

    // --- Notifications ------------------------------------------------------

    function addNotification(n) {
        if (!n)
            return
        // Keep the notification tracked by the server so history and popups
        // can still reach it until dismissed.
        n.tracked = true
        var entry = {
            n: n,
            id: n.id,
            appName: String(n.appName || ""),
            appIcon: String(n.appIcon || ""),
            summary: String(n.summary || ""),
            body: String(n.body || ""),
            urgency: n.urgency,
            time: new Date(),
            hasActions: n.actions && n.actions.length > 0
        }
        history = [entry].concat(history)
        if (panel !== "notifications")
            unread = unread + 1
        // NOTIF-4: DND suppresses popups; NOTIF-6/D-71: a fullscreen window on
        // the active monitor suppresses popups too. The notification stays in
        // history either way.
        var show = !dnd && !activeFullscreen
        notificationArrived(entry, show)
    }

    function dismissEntry(entry) {
        if (!entry)
            return
        if (entry.n) {
            try {
                entry.n.dismiss()
            } catch (e) {
                // The server may already have destroyed it.
            }
        }
        var next = []
        for (var i = 0; i < history.length; i++) {
            if (history[i] !== entry)
                next.push(history[i])
        }
        history = next
        entryDismissed(entry)
    }

    // Dismiss every history entry from an application (D-167, POWER-6: the
    // battery warning is sent with `notify-send -a Power`; connecting the
    // charger dismisses those warnings — popup and history — so the warning
    // stops, NOTIF-2's persistent critical popup included).
    function dismissAppNotifications(appName) {
        var app = String(appName || "")
        if (app === "")
            return
        var victims = []
        for (var i = 0; i < history.length; i++) {
            if (String(history[i].appName || "") === app)
                victims.push(history[i])
        }
        for (var j = 0; j < victims.length; j++)
            dismissEntry(victims[j])
    }

    function invokeEntry(entry) {
        if (!entry)
            return
        if (entry.n && entry.n.actions && entry.n.actions.length > 0) {
            try {
                entry.n.actions[0].invoke()
            } catch (e) {
                // An action may be unavailable for this client.
            }
        }
        dismissEntry(entry)
    }

    function clearHistory() {
        for (var i = 0; i < history.length; i++) {
            if (history[i].n) {
                try {
                    history[i].n.dismiss()
                } catch (e) {}
            }
        }
        history = []
    }

    function setDnd(value) {
        var next = !!value
        if (dnd === next)
            return
        dnd = next
        dndFile.setText(next ? "on\n" : "off\n")
    }

    function toggleDnd() {
        setDnd(!dnd)
    }

    // --- OSD ---------------------------------------------------------------

    function showOsd(kind) {
        osdRequested(String(kind || "volume"))
    }

    function showOsdMessage(title, text) {
        osdMessageRequested(String(title || ""), String(text || ""))
    }

    // --- Files --------------------------------------------------------------

    onPanelChanged: if (panel === "notifications") unread = 0

    FileView {
        id: dndFile
        path: root.dndPath
        preload: true
        printErrors: false
        onLoaded: {
            var t = String(dndFile.text() || "").trim().toLowerCase()
            root.dnd = (t === "on" || t === "true" || t === "1")
        }
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: shellConfigFile
        path: root.shellConfigPath
        preload: true
        printErrors: false
        onLoaded: root.loadShellConfig(shellConfigFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    function loadShellConfig(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (parsed && typeof parsed === "object") {
            if (typeof parsed.barStyle === "string") {
                // Accept the legacy names as well: "floating" was the old
                // pill (closest to dots float), "solid" the old flat bar
                // (dots plain); anything else falls back to the default hug.
                var style = parsed.barStyle
                if (style === "floating")
                    style = Tokens.barStyleFloat
                else if (style === "solid")
                    style = Tokens.barStylePlain
                if (style === Tokens.barStyleHug || style === Tokens.barStyleFloat
                    || style === Tokens.barStylePlain)
                    barStyle = style
                else
                    barStyle = Tokens.barDefaultStyle
            }
            if (parsed.barPosition !== undefined)
                barPosition = normalizeBarPosition(parsed.barPosition)
            else
                barPosition = Tokens.barDefaultPosition
        }
    }

    function loadRecording(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object") {
            recording = false
            return
        }
        recording = !!parsed.recording
        recordingMode = String(parsed.mode || "")
        recordingAudio = !!parsed.audio
        recordingPath = String(parsed.path || "")
        recordingStarted = Number(parsed.started || 0)
    }

    function loadTranslation(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object")
            return
        translationText = String(parsed.text || "")
        translationTarget = String(parsed.target || "")
        translationSource = String(parsed.source || "")
    }

    // --- Processes and state files (Phase 7) --------------------------------

    property bool appearancePending: false

    Timer {
        id: appearanceTimer
        interval: 150
        repeat: false
        onTriggered: root.applyAppearance()
    }

    Process {
        id: appearanceProc
        onExited: {
            if (root.appearancePending) {
                root.appearancePending = false
                root.applyAppearance()
            }
        }
    }

    Process {
        id: recordStopProc
    }

    FileView {
        id: lockStateFile
        path: root.lockStatePath
        preload: true
        printErrors: false
        onLoaded: root.loadLockState(lockStateFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: instanceFile
        path: root.instanceStatePath
        preload: true
        printErrors: false
        onLoaded: root.loadInstanceState(instanceFile.text())
        onLoadFailed: root.loadInstanceState("")
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: recordingFile
        path: root.stateDir + "/recording.json"
        preload: true
        printErrors: false
        onLoaded: root.loadRecording(recordingFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: translationFile
        path: root.stateDir + "/translation.json"
        preload: true
        printErrors: false
        onLoaded: root.loadTranslation(translationFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: idleStateFile
        path: root.idleStatePath
        preload: true
        printErrors: false
        onLoaded: root.loadIdleState(idleStateFile.text())
        onFileChanged: reload()
        watchChanges: true
    }

    FileView {
        id: sidebarStateFile
        path: root.sidebarStatePath
        preload: true
        printErrors: false
        onLoaded: root.loadSidebarState(sidebarStateFile.text())
        onFileChanged: reload()
        watchChanges: true
    }
}
