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
import Quickshell.Services.Notifications
import "shared"
import "shared/Tokens.js" as Tokens

Singleton {
    id: root

    // Open bar panel: "" | control | wifi | bluetooth | audio | tray |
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
    property real batteryTooltipAnchorY: 0
    property var batteryTooltipScreen: null
    // Tooltip on hover of the bar's resource group (BAR-6, D-348, D-358): one
    // for "network", "cpu" and "memory". The hovered Stats item supplies values.
    property bool resourceTooltipOpen: false
    property string resourceTooltipKind: "network"
    property real resourceTooltipAnchorX: 0
    property real resourceTooltipAnchorY: 0
    property var resourceTooltipScreen: null
    property var resourceTooltipStats: null

    // --- Control center extras (D-227) ---------------------------------------
    // On-screen keyboard visibility (dots GlobalStates.oskOpen): session-only.
    property bool oskOpen: false
    // Keep-awake idle inhibitor (dots Persistent.states.idle.inhibit),
    // persisted in ~/.config/quickshell-state/idle.json.
    property bool idleInhibited: false
    readonly property string idleStatePath: stateDir + "/idle.json"
    // Selected tab of the date and time panel (D-311): 0 calendar, 1 to do,
    // 2 timer; persisted in ~/.config/quickshell-state/sidebar.json.
    property int dateTimeTab: 0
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
    // Entries are NotificationEntry objects, saved to disk (D-313).
    property var history: []
    readonly property var popupEntries: history.filter(e => e.popup)
    readonly property int unread: history.filter(e => e.unread).length
    property bool historyLoaded: false
    // Entries taken out by Clear all, until Undo or the timer (NOTIF-3, D-314).
    property var clearedEntries: []
    property bool dnd: false

    // Bar corner style (D-20, D-170, dots-hyprland): "hug" (default — full
    // width, rounded inner corners), "float" (inset with a border) or "plain"
    // (full-width square). `barFloating` is kept as a read-only convenience.
    property string barStyle: Tokens.barDefaultStyle
    readonly property bool barFloating: barStyle === Tokens.barStyleFloat
    // Islands in the size of the Float groups (D-331)
    readonly property bool barCompact: Tokens.barIsIslands(barStyle)
        && ShellSettings.barCompactIslands
    // Bar edge (SETTINGS-2, D-195): top (default, BAR-1), bottom, left or right
    // (left/right use the vertical layout).
    property string barPosition: Tokens.barDefaultPosition

    signal osdRequested(string kind)
    // Message-only OSD (e.g. audio protection warnings, D-196).
    signal osdMessageRequested(string title, string text)

    readonly property string home: String(Quickshell.env("HOME") || "")
    // Runtime state lives beside the stowed config (not inside it) so writing
    // DND/bar style/theme never touches the repo checkout.
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string dndPath: stateDir + "/dnd"
    readonly property string historyPath: stateDir + "/notifications.json"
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

    // Every monitor has its own workspaces (D-330): monitor id * 100 + 1, 2, 3…,
    // assigned by hypr/modules/workspaces.lua, which must use the same block
    // size. Shown to the user is the slot, the number within the block.
    readonly property int workspaceBlock: 100

    function workspaceBase(monitor) {
        return monitor ? Math.max(0, Number(monitor.id)) * workspaceBlock : 0
    }

    function workspaceSlot(id) {
        return (Number(id) - 1) % workspaceBlock + 1
    }

    // Switch one monitor to its workspace `slot`.
    function focusMonitorWorkspace(monitor, slot) {
        if (monitor && monitor.name)
            focusMonitor(monitor.name)
        focusWorkspace(workspaceBase(monitor) + Number(slot))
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
    }

    function closePanel() {
        panelKeyboardFocus = false
        panel = ""
    }

    // The Settings window is its own Quickshell instance (D-202). `page` is a
    // page key of settings.qml, or empty for the first page (D-327).
    function openSettings(page) {
        closePanel()
        Quickshell.execDetached(["env", "SETTINGS_PAGE=" + (page || ""),
            "qs", "-p", Quickshell.shellPath("settings.qml")])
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

    // --- Resource tooltip (BAR-6, D-348, D-358) -----------------------------

    function showResourceTooltip(kind, anchor, screen, stats) {
        resourceTooltipKind = kind
        resourceTooltipAnchorX = anchor.x
        resourceTooltipAnchorY = anchor.y
        resourceTooltipScreen = screen || activeScreen
        resourceTooltipStats = stats
        resourceTooltipOpen = true
    }

    function hideResourceTooltip() {
        resourceTooltipOpen = false
    }

    // --- Battery tooltip (BAR-11, POWER-4, D-178) ---------------------------

    function showBatteryTooltip(anchor, screen) {
        batteryTooltipAnchorX = anchor.x
        batteryTooltipAnchorY = anchor.y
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
            bottomTab: dateTimeTab
        }) + "\n")
    }

    function setDateTimeTab(index) {
        var next = Math.max(0, Math.min(2, Math.round(Number(index) || 0)))
        if (dateTimeTab === next)
            return
        dateTimeTab = next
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
        dateTimeTab = Math.max(0,
            Math.min(2, Math.round(Number(parsed.bottomTab) || 0)))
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
        if (Tokens.barStyles.indexOf(next) < 0)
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

    Component {
        id: entryComponent
        NotificationEntry {
            id: newEntry
            defaultTimeout: ShellSettings.notifTimeout
            onEdited: historySaveTimer.restart()
            onClosedByApp: root.dropEntry(newEntry)
            onTimedOut: root.expireEntry(newEntry)
        }
    }

    function addNotification(n) {
        if (!n)
            return
        // Keep the notification tracked by the server so history and popups
        // can still reach it until dismissed.
        n.tracked = true
        // After a shell reload the server delivers the open notifications
        // again: reconnect them to the saved entries, without a popup (D-313).
        if (n.lastGeneration) {
            for (var i = 0; i < history.length; i++) {
                if (!history[i].n && history[i].saved.serverId === n.id) {
                    history[i].n = n
                    return
                }
            }
        }
        var entry = entryComponent.createObject(root, {
            n: n,
            time: Date.now(),
            unread: !n.lastGeneration && panel !== "notifications"
        })
        history = [entry].concat(history)
        // NOTIF-4: DND suppresses popups; NOTIF-6/D-71: a fullscreen window on
        // the active monitor suppresses popups too, and so does the open
        // notification list (D-313). The notification stays in history.
        entry.popup = !n.lastGeneration && !dnd && !activeFullscreen
            && panel !== "notifications"
        historySaveTimer.restart()
    }

    // Take an entry out of history and popups. It is destroyed late, so the
    // card keeps its content while it animates out.
    function dropEntry(entry) {
        if (!entry || (history.indexOf(entry) === -1
                && clearedEntries.indexOf(entry) === -1))
            return false
        entry.detach()
        history = history.filter(e => e !== entry)
        clearedEntries = clearedEntries.filter(e => e !== entry)
        entry.destroy(2000)
        historySaveTimer.restart()
        return true
    }

    function dismissEntry(entry) {
        var n = entry ? entry.n : null
        if (dropEntry(entry) && n)
            n.dismiss()
    }

    // Popup timeout: the entry stays in history unless the app marked it as
    // transient.
    function expireEntry(entry) {
        entry.popup = false
        if (!entry.isTransient)
            return
        var n = entry.n
        if (dropEntry(entry) && n)
            n.expire()
    }

    // Dismiss every history entry from an application (D-167, POWER-6: the
    // battery warning is sent with `notify-send -a Power`; connecting the
    // charger dismisses those warnings — popup and history — so the warning
    // stops, NOTIF-2's persistent critical popup included).
    function dismissAppNotifications(appName) {
        var app = String(appName || "")
        if (app === "")
            return
        var victims = history.concat(clearedEntries)
            .filter(e => e.appName === app)
        for (var j = 0; j < victims.length; j++)
            dismissEntry(victims[j])
    }

    // Run an action ("default" when the card itself is clicked), then dismiss.
    function invokeAction(entry, identifier) {
        if (!entry)
            return
        var actions = entry.n ? entry.n.actions : []
        for (var i = 0; i < actions.length; i++) {
            if (actions[i].identifier === identifier) {
                actions[i].invoke()
                break
            }
        }
        dismissEntry(entry)
    }

    function invokeEntry(entry) {
        invokeAction(entry, "default")
    }

    // Clear all: the entries leave the list at once, but their notifications
    // are only dismissed when Undo is no longer offered.
    function clearHistory() {
        if (history.length === 0)
            return
        commitClear()
        for (var i = 0; i < history.length; i++)
            history[i].popup = false
        clearedEntries = history
        history = []
        clearTimer.restart()
        historySaveTimer.restart()
    }

    function undoClear() {
        clearTimer.stop()
        history = history.concat(clearedEntries).sort((a, b) => b.time - a.time)
        clearedEntries = []
        historySaveTimer.restart()
    }

    function commitClear() {
        clearTimer.stop()
        var entries = clearedEntries
        for (var i = 0; i < entries.length; i++)
            dismissEntry(entries[i])
    }

    Timer {
        id: clearTimer
        interval: Tokens.notificationUndoTime
        onTriggered: root.commitClear()
    }

    function saveHistory() {
        if (!historyLoaded)
            return
        historyFile.setText(JSON.stringify(history.slice(0, 200).map(e => {
            var record = e.snapshot()
            record.time = e.time
            record.unread = e.unread
            // Only meaningful until the shell process ends (see addNotification).
            record.serverId = e.n ? e.n.id : 0
            return record
        })))
    }

    function loadHistory(text) {
        if (historyLoaded)
            return
        var records = []
        try {
            records = JSON.parse(text)
        } catch (e) {}
        var restored = []
        for (var i = 0; Array.isArray(records) && i < records.length; i++) {
            var record = records[i]
            if (!record)
                continue
            // Already delivered again by the server after a reload.
            var live = history.find(e => e.n && e.n.lastGeneration
                && e.n.id === record.serverId)
            if (live) {
                live.time = Number(record.time) || live.time
                live.unread = !!record.unread
                continue
            }
            restored.push(entryComponent.createObject(root, {
                saved: record,
                time: Number(record.time) || 0,
                unread: !!record.unread
            }))
        }
        history = history.concat(restored).sort((a, b) => b.time - a.time)
        historyLoaded = true
        historySaveTimer.restart()
    }

    Timer {
        id: historySaveTimer
        interval: 200
        onTriggered: root.saveHistory()
    }

    FileView {
        id: historyFile
        path: root.historyPath
        preload: true
        printErrors: false
        onLoaded: root.loadHistory(historyFile.text())
        onLoadFailed: root.loadHistory("[]")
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

    // Opening the notification list marks everything read and replaces the
    // popups.
    onPanelChanged: {
        if (panel !== "notifications")
            return
        for (var i = 0; i < history.length; i++) {
            history[i].unread = false
            history[i].popup = false
        }
        historySaveTimer.restart()
    }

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
                barStyle = Tokens.barStyles.indexOf(style) >= 0
                    ? style : Tokens.barDefaultStyle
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
