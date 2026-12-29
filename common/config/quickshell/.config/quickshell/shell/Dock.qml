import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Bottom auto-hiding dock on the primary display (DOCK-1…7, D-10, D-41, D-71,
// Phase 8, D-146…D-151).
//
// One layer-shell PanelWindow on the primary monitor (Hyprland monitor id 0,
// D-41). The window sits on the bottom edge with no exclusive zone; a 4 px
// hover strip at the screen edge reveals the floating rounded surface (slide
// animation), moving the pointer off the surface hides it again. While a
// window is fullscreen on that monitor the window is hidden completely and the
// hover strip no longer exists (DOCK-7, D-71).
//
// Order (DOCK-2): pinned apps in the fixed order of ShellSettings.pinnedApps,
// then running unpinned apps sorted by name. Every app shows its icon plus a
// running dot and a focus indicator; left click launches a stopped app or
// focuses/cycles its windows (DOCK-3), hover shows the app name, right click
// opens the pin/unpin + close-all-windows menu (DOCK-4), which dismisses on an
// outside click (scrim), Esc or selecting a row. The app list is built
// from the Hyprland workspace toplevels and DesktopEntries and rebuilt live as
// windows open and close (DOCK-5); windows that report no app id fall back to
// their title or a per-window key (D-153). Pins are stored in settings.json
// (DOCK-6).
PanelWindow {
    id: win

    // Primary display: Hyprland monitor id 0, else the first screen (D-41).
    readonly property var primaryScreen: {
        var screens = Quickshell.screens
        if (!screens || screens.length === 0)
            return null
        for (var i = 0; i < screens.length; i++) {
            var m = Hyprland.monitorFor(screens[i])
            if (m && Number(m.id) === 0)
                return screens[i]
        }
        return screens[0]
    }

    screen: primaryScreen
    visible: !fullscreenOnMonitor
    // While the right-click menu is open the window expands to the whole screen
    // so an outside click anywhere reaches the scrim below and closes the menu
    // (D-155); otherwise it is only as tall as the tooltip/menu room + dock.
    anchors {
        top: win.menuOpen
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Tokens.dockWindowHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-dock"

    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool fullscreenOnMonitor: {
        var ws = monitor ? monitor.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    // Auto-hide state (DOCK-1)
    property bool revealed: false
    // Slide offset of the dock surface: 0 when revealed, below the screen edge
    // when hidden. The reveal animation runs on this value, never on the
    // surface's y — the window height changes when the menu opens (D-155), so
    // animating y would slide the dock down from the top of the screen (D-156).
    property real revealOffset: revealed ? 0
        : Tokens.dockHeight + Tokens.dockOuterGap + Tokens.gapSmall
    Behavior on revealOffset {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationMenu)
            easing.type: Easing.OutCubic
        }
    }
    property string hoveredKey: ""
    property real menuAnchorX: 0
    // True while the right-click menu is open (D-155): the window covers the
    // screen and the mask is full-screen so outside clicks reach the scrim.
    readonly property bool menuOpen: ShellState.dockMenu !== ""
    // Ignore the hover loss caused by the window growing to full screen.
    property bool menuResizeGrace: false
    // Bumped when the desktop entry index changes so the app list re-resolves
    property int appsRevision: 0

    // --- Desktop entry resolution (DOCK-2, DOCK-5) ---------------------------

    function entryForId(id) {
        var key = String(id || "").replace(/\.desktop$/i, "")
        if (key === "")
            return null
        var e = DesktopEntries.byId(key)
        if (e)
            return e
        e = DesktopEntries.byId(key + ".desktop")
        if (e)
            return e
        return DesktopEntries.heuristicLookup(key)
    }

    // Desktop entry matched exactly by id or StartupWMClass (no heuristic
    // guessing) — used for window classes and, for windows that report no app
    // id, for the window title (D-153).
    function exactEntry(text) {
        var key = String(text || "").trim().toLowerCase()
        if (key === "")
            return null
        var list = DesktopEntries.applications.values
        for (var i = 0; i < list.length; i++) {
            var e = list[i]
            var entryId = String(e.id || "").toLowerCase()
            if (entryId === key || entryId === key + ".desktop")
                return e
            if (String(e.startupClass || "").toLowerCase() === key)
                return e
        }
        return null
    }

    function entryForAppId(appId) {
        var id = String(appId || "")
        if (id === "")
            return null
        var e = exactEntry(id)
        if (e)
            return e
        return DesktopEntries.heuristicLookup(id)
    }

    // All Hyprland toplevels with their window addresses (HyprlandToplevel
    // objects from the workspaces); the app id comes from their Wayland
    // handle (`.wayland.appId`), which also works for XWayland clients whose
    // WM class is reported there (DOCK-5, D-150).
    function currentToplevels() {
        var out = []
        var wss = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (var w = 0; w < wss.length; w++) {
            var ws = wss[w]
            var list = ws && ws.toplevels ? ws.toplevels.values : []
            for (var i = 0; i < list.length; i++) {
                var t = list[i]
                if (t && out.indexOf(t) < 0)
                    out.push(t)
            }
        }
        return out
    }

    function windowAppId(win) {
        if (!win)
            return ""
        var id = win.wayland ? String(win.wayland.appId || "") : ""
        if (id === "")
            id = String(win.appId || "")
        return id
    }

    // Resolves a window to its dock key and desktop entry (DOCK-2, DOCK-5):
    // the app id first (Wayland handle, then Hyprland class, D-150); windows
    // that report no app id at all (e.g. vkcube) fall back to the window title
    // matched exactly against desktop entries, else to a per-window key so the
    // window still gets an entry instead of being dropped (D-153).
    function windowKeyEntry(win) {
        if (!win)
            return { key: "", entry: null }
        var appId = windowAppId(win)
        if (appId !== "") {
            var e0 = entryForAppId(appId)
            return { key: e0 ? String(e0.id) : appId.toLowerCase(), entry: e0 }
        }
        var title = String(win.title || "").trim()
        var e1 = exactEntry(title)
        if (e1)
            return { key: String(e1.id), entry: e1 }
        var addr = String(win.address || "")
        if (addr === "")
            return { key: "", entry: null }
        return { key: "win:" + addr, entry: null }
    }

    // Builds the dock model from the pinned list and the live toplevels
    // (DOCK-2, DOCK-5, DOCK-6). Never throws when a window or entry is gone.
    function buildApps() {
        var bump = appsRevision
        var pinned = ShellSettings.pinnedApps || []
        var toplevels = currentToplevels()
        var groups = []
        var byKey = {}

        // Pinned apps in the fixed config order. Pins without an installed
        // desktop entry are skipped unless a window of that app is running
        // (default pins for apps installed later — D-149).
        for (var i = 0; i < pinned.length; i++) {
            var pinId = String(pinned[i] || "").replace(/\.desktop$/i, "")
            if (pinId === "")
                continue
            var entry = entryForId(pinId)
            var resolvedKey = entry ? String(entry.id) : pinId
            if (byKey[resolvedKey])
                continue
            var wins = []
            for (var t = 0; t < toplevels.length; t++) {
                var we = windowKeyEntry(toplevels[t])
                if (we.key !== "" && we.key.toLowerCase() === resolvedKey.toLowerCase())
                    wins.push(toplevels[t])
            }
            if (!entry && wins.length === 0)
                continue
            var item = {
                key: resolvedKey,
                pinKey: pinId,
                pinned: true,
                entry: entry,
                name: entry ? String(entry.name || resolvedKey) : resolvedKey,
                icon: entry ? String(entry.icon || "") : "",
                windows: wins
            }
            byKey[resolvedKey] = item
            groups.push(item)
        }

        // Running unpinned apps, grouped by their dock key (DOCK-5).
        for (var k = 0; k < toplevels.length; k++) {
            var tl = toplevels[k]
            var wke = windowKeyEntry(tl)
            var key = wke.key
            if (key === "")
                continue
            if (!byKey[key]) {
                var tlEntry = wke.entry
                var entryItem = {
                    key: key,
                    pinKey: key,
                    pinned: false,
                    entry: tlEntry,
                    name: tlEntry ? String(tlEntry.name || key)
                        : (String(tl.title || "").trim() || "Window"),
                    icon: tlEntry ? String(tlEntry.icon || "") : "",
                    windows: []
                }
                byKey[key] = entryItem
                groups.push(entryItem)
            }
            byKey[key].windows.push(tl)
        }

        var pinnedOut = []
        var runningOut = []
        for (var g = 0; g < groups.length; g++) {
            if (groups[g].pinned)
                pinnedOut.push(groups[g])
            else
                runningOut.push(groups[g])
        }
        runningOut.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return pinnedOut.concat(runningOut)
    }

    readonly property var apps: buildApps()

    function findApp(key) {
        var list = apps
        for (var i = 0; i < list.length; i++) {
            if (list[i].key === key)
                return list[i]
        }
        return null
    }

    // The app whose right-click menu is open (D-147). Updated imperatively from
    // the apps model and ShellState.dockMenu instead of a binding: a bound
    // `findApp(...)` call is reported as a binding loop by Qt and stopped
    // updating once the menu opened at runtime (D-156).
    property var menuItem: null

    function refreshMenuItem() {
        var list = apps
        var key = ShellState.dockMenu
        var found = null
        for (var i = 0; i < list.length; i++) {
            if (list[i].key === key) {
                found = list[i]
                break
            }
        }
        menuItem = found
    }

    Connections {
        target: ShellState
        function onDockMenuChanged() {
            win.refreshMenuItem()
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            win.appsRevision++
        }
    }

    onFullscreenOnMonitorChanged: {
        if (fullscreenOnMonitor) {
            revealed = false
            hoveredKey = ""
            hideTimer.stop()
            ShellState.closeDockMenu()
        }
    }

    onHeightChanged: {
        dockMask.changed()
        dockStripRegion.changed()
    }
    onMenuOpenChanged: {
        dockMask.changed()
        if (menuOpen) {
            // Menu opens: keep the dock revealed while the window grows to
            // full screen so the outside-click scrim can catch clicks (D-155).
            hideTimer.stop()
            revealed = true
            menuResizeGrace = true
            menuResizeGraceTimer.restart()
        } else {
            menuResizeGrace = false
            menuResizeGraceTimer.stop()
        }
    }

    Timer {
        id: menuResizeGraceTimer
        interval: 150
        repeat: false
        onTriggered: win.menuResizeGrace = false
    }

    onAppsChanged: {
        // An app that disappears while hovered destroys its button without an
        // exit event: drop the stale hover so the dock can hide again (D-153).
        if (hoveredKey !== "" && !findApp(hoveredKey))
            hoveredKey = ""
        if (apps.length === 0) {
            revealed = false
            hoveredKey = ""
            ShellState.closeDockMenu()
        }
        refreshMenuItem()
    }

    Component.onCompleted: {
        if (apps.length === 0)
            revealed = false
        refreshMenuItem()
    }

    // --- Actions (DOCK-3, DOCK-4) --------------------------------------------

    // Desktop Entry Exec tokenizer: respects double quotes, drops field codes
    // (same handling as the launcher — LAUNCH-4).
    function parseExec(execLine) {
        var out = []
        var cur = ""
        var inQuote = false
        var s = String(execLine || "")
        for (var i = 0; i < s.length; i++) {
            var c = s.charAt(i)
            if (c === '"') {
                inQuote = !inQuote
                continue
            }
            if (!inQuote && /\s/.test(c)) {
                if (cur !== "") {
                    out.push(cur)
                    cur = ""
                }
                continue
            }
            cur += c
        }
        if (cur !== "")
            out.push(cur)
        var cleaned = []
        for (var j = 0; j < out.length; j++) {
            var tok = out[j]
            if (tok === "%f" || tok === "%F" || tok === "%u" || tok === "%U"
                || tok === "%i" || tok === "%c" || tok === "%k")
                continue
            cleaned.push(tok)
        }
        return cleaned
    }

    function launchApp(item) {
        if (!item)
            return
        var app = item.entry
        if (!app) {
            // No desktop entry: focus one of its windows if running (DOCK-5).
            if (item.windows && item.windows.length > 0)
                focusWindow(item.windows[0])
            return
        }
        if (app.runInTerminal) {
            var tokens = parseExec(app.execString)
            var cmd = ["foot", "-e"]
            if (tokens.length > 0)
                cmd = cmd.concat(tokens)
            else
                cmd.push("sh", "-c", String(app.execString || ""))
            Quickshell.execDetached(cmd)
        } else {
            app.execute()
        }
    }

    function focusWindow(win) {
        if (!win)
            return
        var addr = String(win.address || "")
        if (win.workspace) {
            if (win.workspace.monitor && win.workspace.monitor.name)
                ShellState.focusMonitor(win.workspace.monitor.name)
            if (typeof win.workspace.activate === "function")
                win.workspace.activate()
        }
        if (addr !== "") {
            ShellState.focusWindow(addr)
        } else if (win.wayland && typeof win.wayland.activate === "function") {
            win.wayland.activate()
        }
    }

    // DOCK-3: left click launches a stopped app or focuses/cycles the running
    // app's windows.
    function activateApp(item) {
        if (!item)
            return
        ShellState.closeDockMenu()
        var wins = item.windows || []
        if (wins.length === 0) {
            launchApp(item)
            return
        }
        var cur = -1
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i]
            if (w && ((w.wayland && w.wayland.activated) || w.activated)) {
                cur = i
                break
            }
        }
        focusWindow(wins[(cur + 1) % wins.length])
    }

    // DOCK-4: close all windows of the app.
    function closeAppWindows(item) {
        if (!item)
            return
        var wins = (item.windows || []).slice()
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i]
            if (!w)
                continue
            try {
                if (w.wayland && typeof w.wayland.close === "function")
                    w.wayland.close()
                else if (typeof w.close === "function")
                    w.close()
            } catch (e) {
                // The window may already be gone (DOCK-5).
            }
        }
    }

    function openMenu(item, anchorX) {
        if (!item)
            return
        if (ShellState.dockMenu === item.key) {
            ShellState.closeDockMenu()
            return
        }
        menuAnchorX = Number(anchorX || 0)
        ShellState.setDockMenu(item.key)
    }

    // DOCK-4/DOCK-6: pinned rows remove their configured pin key; running
    // unpinned rows pin their resolved desktop entry id (D-151). A class-less
    // window without a desktop entry (D-153) cannot be pinned.
    function togglePin(item) {
        if (!item)
            return
        if (item.pinned)
            ShellSettings.unpin(item.pinKey || item.key)
        else if (item.entry !== null)
            ShellSettings.pin(item.key)
        ShellState.closeDockMenu()
    }

    // --- Auto-hide logic (DOCK-1, DOCK-7) ------------------------------------

    function pointerOverDock() {
        if (hoverStrip.containsMouse)
            return true
        if (!revealed)
            return false
        if (surfaceMouse.containsMouse || hoveredKey !== "" || menuHovered || menuMouse.containsMouse)
            return true
        return false
    }

    function maybeHide() {
        // Opening the menu resizes the window to full screen; Qt drops the
        // hover state for a moment, so that transient exit must not hide the
        // dock (D-155).
        if (menuResizeGrace)
            return
        if (pointerOverDock())
            return
        hideTimer.restart()
    }

    Timer {
        id: hideTimer
        interval: Tokens.dockHideDelay
        repeat: false
        onTriggered: {
            if (win.pointerOverDock())
                return
            if (ShellState.dockMenu !== "")
                ShellState.closeDockMenu()
            win.hoveredKey = ""
            win.revealed = false
        }
    }

    // Input mask (DOCK-1, D-155): hidden -> only the bottom hover strip accepts
    // the pointer (clicks elsewhere pass through to the windows below);
    // revealed -> the dock surface, the context menu and the bottom strip;
    // menu open -> the whole screen, so a click outside the menu is caught by
    // the scrim and dismisses it.
    readonly property real menuLeft: menu.visible ? menu.x : dockSurface.x
    readonly property real menuRight: menu.visible ? menu.x + menu.width
        : dockSurface.x + dockSurface.width
    readonly property real maskLeft: Math.max(0,
        Math.min(dockSurface.x, menuLeft) - Tokens.dockOuterGap)
    readonly property real maskRight: Math.min(win.width,
        Math.max(dockSurface.x + dockSurface.width, menuRight) + Tokens.dockOuterGap)

    mask: Region {
        id: dockMask
        x: win.menuOpen ? 0 : (win.revealed ? Math.round(win.maskLeft) : 0)
        y: win.menuOpen ? 0 : (win.revealed ? 0 : Math.max(0, win.height - Tokens.dockHoverStrip))
        width: win.menuOpen ? win.width
            : (win.revealed ? Math.max(1, Math.round(win.maskRight - win.maskLeft)) : win.width)
        height: win.menuOpen ? win.height : (win.revealed ? win.height : Tokens.dockHoverStrip)

        // The screen-bottom strip stays active so the pointer resting at the
        // bottom edge keeps the dock revealed and immediately re-reveals it.
        Region {
            id: dockStripRegion
            x: 0
            y: win.height - Tokens.dockHoverStrip
            width: win.width
            height: Tokens.dockHoverStrip
        }

        onXChanged: changed()
        onYChanged: changed()
        onWidthChanged: changed()
        onHeightChanged: changed()
    }

    // Click-outside dismissal for the right-click menu (D-155): while the menu
    // is open the window covers the screen behind the dock surface and menu, so
    // any click outside the menu lands here (or on a button) and closes it.
    MouseArea {
        id: menuScrim
        anchors.fill: parent
        visible: win.menuOpen
        enabled: win.menuOpen
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        z: 0
        onPressed: ShellState.closeDockMenu()
        // Moving the pointer off the dock/menu onto the scrim is a leave like
        // before the window became full screen (DOCK-4: the menu closes).
        onContainsMouseChanged: if (containsMouse) win.maybeHide()
    }

    // Pointer reaches the bottom edge -> reveal (DOCK-1, DOCK-7: the whole
    // window is invisible while fullscreen so this strip does not exist then).
    MouseArea {
        id: hoverStrip
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: Tokens.dockHoverStrip
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        z: 1
        onEntered: {
            hideTimer.stop()
            if (win.apps.length > 0)
                win.revealed = true
        }
        onExited: win.maybeHide()
    }

    // --- Dock surface (DOCK-1, DOCK-2, D-20 design tokens) -------------------

    Rectangle {
        id: dockSurface
        z: 2
        visible: win.apps.length > 0
        width: dockRow.implicitWidth + Tokens.dockPadding * 2
        height: Tokens.dockHeight
        x: Math.round((win.width - width) / 2)
        // The slide animates the reveal offset, not `y`: opening the menu grows
        // the window to full screen (D-155) and `y` changes with the window
        // height, which must not animate the dock from the top of the screen
        // (D-156).
        y: win.height - Tokens.dockHeight - Tokens.dockOuterGap + win.revealOffset
        radius: Tokens.radiusLarge
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
        opacity: win.revealed ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        // Hover background of the surface (keeps the dock revealed while the
        // pointer is over the dock; buttons handle the clicks themselves).
        MouseArea {
            id: surfaceMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onContainsMouseChanged: {
                if (containsMouse) {
                    hideTimer.stop()
                    win.revealed = true
                } else {
                    win.maybeHide()
                }
            }
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            Repeater {
                model: win.apps

                delegate: Item {
                    id: appButton
                    required property var modelData

                    readonly property bool running: (modelData.windows || []).length > 0
                    // Focus follows the Wayland toplevel's activated flag; the
                    // Hyprland toplevel object reported it as false for the
                    // focused window on Hyprland 0.57 (D-150).
                    readonly property bool focused: {
                        var wins = modelData.windows || []
                        for (var i = 0; i < wins.length; i++) {
                            var w = wins[i]
                            if (!w)
                                continue
                            if ((w.wayland && w.wayland.activated) || w.activated)
                                return true
                        }
                        return false
                    }

                    width: Tokens.dockButtonSize
                    height: Tokens.dockButtonSize

                    // Focus / hover background (DOCK-2 focus indicator)
                    Rectangle {
                        id: buttonBg
                        anchors.fill: parent
                        radius: Tokens.radiusSmall
                        color: appButton.focused ? Theme.c.colLayer1Active
                            : (buttonMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")

                        Behavior on color {
                            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                        }
                    }

                    Image {
                        id: appIcon
                        anchors.centerIn: parent
                        width: Tokens.dockIconSize
                        height: Tokens.dockIconSize
                        source: appButton.modelData.icon
                            ? Quickshell.iconPath(appButton.modelData.icon, true) : ""
                        visible: source !== ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        sourceSize.width: Tokens.dockIconSize * 2
                        sourceSize.height: Tokens.dockIconSize * 2
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: !appButton.modelData.icon
                            || Quickshell.iconPath(appButton.modelData.icon, true) === ""
                        name: "apps"
                        size: Tokens.iconSizeLarge
                        color: Theme.c.colSubtext
                    }

                    // Running dot and focus indicator (DOCK-2)
                    Item {
                        id: indicatorSlot
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Tokens.dockIndicatorMargin
                        width: Tokens.dockFocusIndicator
                        height: Tokens.dockIndicatorHeight

                        Rectangle {
                            id: runningDot
                            anchors.centerIn: parent
                            visible: appButton.running
                            width: Tokens.dockRunningDot
                            height: Tokens.dockRunningDot
                            radius: Tokens.radiusFull
                            color: Theme.c.colSubtext
                        }

                        Rectangle {
                            id: focusIndicator
                            anchors.centerIn: parent
                            visible: appButton.focused
                            width: Tokens.dockFocusIndicator
                            height: Tokens.dockIndicatorHeight
                            radius: Tokens.radiusFull
                            color: Theme.c.colPrimary
                        }
                    }

                    // Hover tooltip with the app name (DOCK-3)
                    Rectangle {
                        id: tooltip
                        z: 5
                        visible: win.hoveredKey === appButton.modelData.key
                            && ShellState.dockMenu === "" && !win.fullscreenOnMonitor
                        width: tooltipText.implicitWidth + Tokens.gapMedium * 2
                        height: Tokens.dockTooltipHeight
                        radius: Tokens.radiusVerySmall
                        color: Theme.c.colLayer1
                        border.width: Tokens.borderWidth
                        border.color: Theme.c.colLayer1Border
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -(height + Tokens.dockPadding + Tokens.dockTooltipGap)

                        Text {
                            id: tooltipText
                            anchors.centerIn: parent
                            text: String(appButton.modelData.name || "")
                            color: Theme.c.colOnLayer1
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        id: buttonMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        onEntered: {
                            hideTimer.stop()
                            win.hoveredKey = appButton.modelData.key
                            win.revealed = true
                        }
                        onExited: {
                            if (win.hoveredKey === appButton.modelData.key)
                                win.hoveredKey = ""
                            win.maybeHide()
                        }
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                win.openMenu(appButton.modelData,
                                    dockSurface.x + dockRow.x + appButton.x + appButton.width / 2)
                            } else {
                                win.activateApp(appButton.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Right-click menu (DOCK-4) -------------------------------------------

    Rectangle {
        id: menu
        z: 10
        visible: win.menuItem !== null
        readonly property var item: win.menuItem
        readonly property bool anyRowHovered: pinRow.hovered || closeRow.hovered

        width: Tokens.dockMenuWidth
        height: menuColumn.implicitHeight + Tokens.gapSmall * 2
        x: Math.max(Tokens.dockOuterGap,
            Math.min(win.width - width - Tokens.dockOuterGap, win.menuAnchorX - width / 2))
        y: win.height - Tokens.dockOuterGap - Tokens.dockHeight - Tokens.dockTooltipGap - height
        radius: Tokens.radiusNormal
        color: Theme.c.colLayer1
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer1Border

        MouseArea {
            id: menuMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onContainsMouseChanged: {
                if (containsMouse) {
                    hideTimer.stop()
                    win.revealed = true
                } else {
                    win.maybeHide()
                }
            }
        }

        Column {
            id: menuColumn
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Tokens.gapSmall
            spacing: Tokens.gapTiny

            DockMenuItem {
                id: pinRow
                // Only apps with a desktop entry (or an existing pin) can be
                // pinned; a class-less window without an entry (D-153) gets
                // the close row only.
                visible: menu.item !== null && (menu.item.entry !== null || menu.item.pinned)
                width: parent.width
                icon: "push_pin"
                title: menu.item && menu.item.pinned ? "Unpin from dock" : "Pin to dock"
                onClicked: win.togglePin(menu.item)
            }

            DockMenuItem {
                id: closeRow
                visible: menu.item && (menu.item.windows || []).length > 0
                width: parent.width
                icon: "close"
                title: "Close all windows"
                onClicked: {
                    win.closeAppWindows(menu.item)
                    ShellState.closeDockMenu()
                }
            }
        }
    }

    readonly property bool menuHovered: menu.visible && (menu.anyRowHovered
        || (ShellState.dockMenu !== "" && menuMouse.containsMouse))
}
