import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Dots-hyprland `ii` overlay subsystem (overlay.*, crosshair.*; Phase 12).
//
// A single full-screen layer-shell surface (namespace `quickshell:overlay`,
// WlrLayer.Overlay, exclusionMode Ignore) that hosts the widget overlay:
//   - a scrim + taskbar + draggable widget frames while the overlay is open;
//   - pinned widgets stay visible (and, when not click-through, keep their own
//     input region) after the overlay is closed;
//   - when the overlay is closed and nothing is pinned the Loader destroys the
//     surface entirely, so the window is completely click-through/invisible.
//
// The open state is owned here (not ShellState, D-203). Persisted runtime
// state lives in ~/.config/quickshell-state/overlay.json:
//   {"open":["crosshair","floatingImage"],
//    "crosshair":{"pinned":false,"clickthrough":true,"x":827,"y":441,
//                 "width":250,"height":100},
//    "floatingImage":{"pinned":false,"clickthrough":true,"x":0,"y":0,
//                     "width":0,"height":0}}
//
// IPC: `qs -c shell ipc call overlay toggle` (also open/close).
// Global shortcut: `quickshell:overlayToggle`.
Scope {
    id: root

    // Widget catalogue (dots OverlayContext.availableWidgets; only the two
    // ported widgets exist in my-arch).
    readonly property var availableWidgets: [
        { identifier: "crosshair", materialSymbol: "point_scan" },
        { identifier: "floatingImage", materialSymbol: "imagesmode" }
    ]

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string statePath: stateDir + "/overlay.json"
    readonly property string tempImagesDir: "/tmp/quickshell/media/images"

    // Overlay visibility (dots GlobalStates.overlayOpen). Not persisted.
    property bool overlayOpen: false

    // Widgets currently present in the overlay (dots Persistent.states.overlay.open).
    property var openWidgets: ["crosshair", "floatingImage"]

    readonly property var defaultWidgetStates: ({
        crosshair: { pinned: false, clickthrough: true, x: 827, y: 441, width: 250, height: 100 },
        floatingImage: { pinned: false, clickthrough: true, x: 0, y: 0, width: 0, height: 0 }
    })

    property var widgetStates: ({
        crosshair: { pinned: false, clickthrough: true, x: 827, y: 441, width: 250, height: 100 },
        floatingImage: { pinned: false, clickthrough: true, x: 0, y: 0, width: 0, height: 0 }
    })

    // True while a FileView load is applying state (suppresses write-back).
    property bool loading: false

    // Items registered by pinned, click-through-disabled widgets; the window
    // input mask is restricted to these when the overlay is closed.
    property var clickableItems: []
    property var maskRegions: []
    property Component regionComponent: Component {
        Region {}
    }

    signal recenterRequested(string identifier)

    readonly property int pinnedWidgetCount: {
        var count = 0
        var list = root.openWidgets || []
        var states = root.widgetStates || {}
        for (var i = 0; i < list.length; i++) {
            var entry = states[list[i]]
            if (entry && entry.pinned === true)
                count++
        }
        return count
    }
    readonly property bool hasPinnedWidgets: pinnedWidgetCount > 0

    readonly property bool hasClickablePinned: {
        var list = root.openWidgets || []
        var states = root.widgetStates || {}
        for (var i = 0; i < list.length; i++) {
            var entry = states[list[i]]
            if (entry && entry.pinned === true && entry.clickthrough === false)
                return true
        }
        return false
    }

    function stateFor(identifier) {
        var entry = root.widgetStates ? root.widgetStates[identifier] : null
        var defaults = root.defaultWidgetStates[identifier]
            || { pinned: false, clickthrough: true, x: 0, y: 0, width: 0, height: 0 }
        if (!entry || typeof entry !== "object") {
            return {
                pinned: defaults.pinned === true,
                clickthrough: defaults.clickthrough !== false,
                x: Number(defaults.x) || 0,
                y: Number(defaults.y) || 0,
                width: Number(defaults.width) || 0,
                height: Number(defaults.height) || 0
            }
        }
        return {
            pinned: entry.pinned === true,
            clickthrough: entry.clickthrough !== false,
            x: Number(entry.x) || 0,
            y: Number(entry.y) || 0,
            width: Number(entry.width) || 0,
            height: Number(entry.height) || 0
        }
    }

    function isAvailable(identifier) {
        for (var i = 0; i < root.availableWidgets.length; i++) {
            if (root.availableWidgets[i].identifier === identifier)
                return true
        }
        return false
    }

    function isWidgetOpen(identifier) {
        return (root.openWidgets || []).indexOf(identifier) >= 0
    }

    function toggleWidget(identifier) {
        if (!root.isAvailable(identifier))
            return
        var list = (root.openWidgets || []).slice()
        var idx = list.indexOf(identifier)
        if (idx >= 0)
            list.splice(idx, 1)
        else
            list.push(identifier)
        root.openWidgets = list
        root.persist()
    }

    function closeWidget(identifier) {
        var list = (root.openWidgets || []).slice()
        var idx = list.indexOf(identifier)
        if (idx < 0)
            return
        list.splice(idx, 1)
        root.openWidgets = list
        root.persist()
    }

    function updateWidget(identifier, patch) {
        var next = {}
        var current = root.widgetStates || {}
        for (var key in current)
            next[key] = current[key]
        var cur = root.stateFor(identifier)
        next[identifier] = {
            pinned: patch.pinned !== undefined ? !!patch.pinned : cur.pinned,
            clickthrough: patch.clickthrough !== undefined ? !!patch.clickthrough : cur.clickthrough,
            x: patch.x !== undefined ? Math.round(Number(patch.x) || 0) : cur.x,
            y: patch.y !== undefined ? Math.round(Number(patch.y) || 0) : cur.y,
            width: patch.width !== undefined ? Math.round(Number(patch.width) || 0) : cur.width,
            height: patch.height !== undefined ? Math.round(Number(patch.height) || 0) : cur.height
        }
        root.widgetStates = next
        root.persist()
    }

    function setWidgetPinned(identifier, pinned) {
        root.updateWidget(identifier, { pinned: !!pinned })
    }

    function setWidgetClickthrough(identifier, clickthrough) {
        root.updateWidget(identifier, { clickthrough: !!clickthrough })
    }

    function setGeometry(identifier, x, y, width, height) {
        root.updateWidget(identifier, {
            x: Math.round(Number(x) || 0),
            y: Math.round(Number(y) || 0),
            width: Math.round(Number(width) || 0),
            height: Math.round(Number(height) || 0)
        })
    }

    function requestRecenter(identifier) {
        root.recenterRequested(String(identifier || ""))
    }

    // --- Click-through input mask registration (dots OverlayContext) ---------

    function registerClickableWidget(item, clickable) {
        if (!item)
            return
        var idx = root.clickableItems.indexOf(item)
        if (clickable) {
            if (idx === -1) {
                var next = root.clickableItems.slice()
                next.push(item)
                root.clickableItems = next
                root.rebuildMaskRegions()
            }
        } else if (idx !== -1) {
            var next2 = root.clickableItems.slice()
            next2.splice(idx, 1)
            root.clickableItems = next2
            root.rebuildMaskRegions()
        }
    }

    function rebuildMaskRegions() {
        var regions = []
        for (var i = 0; i < root.clickableItems.length; i++) {
            var region = root.regionComponent.createObject(root, {
                item: root.clickableItems[i]
            })
            if (region)
                regions.push(region)
        }
        root.maskRegions = regions
    }

    // --- State persistence ---------------------------------------------------

    function persist() {
        if (root.loading || !overlayFile)
            return
        var payload = { open: (root.openWidgets || []).slice() }
        for (var i = 0; i < root.availableWidgets.length; i++) {
            var id = root.availableWidgets[i].identifier
            payload[id] = root.stateFor(id)
        }
        overlayFile.setText(JSON.stringify(payload, null, 2) + "\n")
    }

    function loadState(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object")
            return
        root.loading = true
        var states = {}
        for (var i = 0; i < root.availableWidgets.length; i++) {
            var id = root.availableWidgets[i].identifier
            var defaults = root.defaultWidgetStates[id]
                || { pinned: false, clickthrough: true, x: 0, y: 0, width: 0, height: 0 }
            var p = parsed[id] && typeof parsed[id] === "object" ? parsed[id] : {}
            states[id] = {
                pinned: typeof p.pinned === "boolean" ? p.pinned : defaults.pinned,
                clickthrough: typeof p.clickthrough === "boolean" ? p.clickthrough : defaults.clickthrough,
                x: p.x !== undefined && isFinite(Number(p.x)) ? Number(p.x) : defaults.x,
                y: p.y !== undefined && isFinite(Number(p.y)) ? Number(p.y) : defaults.y,
                width: p.width !== undefined && isFinite(Number(p.width)) ? Number(p.width) : defaults.width,
                height: p.height !== undefined && isFinite(Number(p.height)) ? Number(p.height) : defaults.height
            }
        }
        root.widgetStates = states
        if (Array.isArray(parsed.open)) {
            var open = []
            for (var j = 0; j < parsed.open.length; j++) {
                var entry = String(parsed.open[j] || "")
                if (root.isAvailable(entry) && open.indexOf(entry) < 0)
                    open.push(entry)
            }
            root.openWidgets = open
        }
        root.loading = false
    }

    function shQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    Component.onCompleted: {
        // Same as dots Directories.qml: clean downloaded media and make sure
        // the temp image directory and the state directory exist.
        prepareProc.command = [
            "bash", "-c",
            "rm -rf " + root.shQuote(root.tempImagesDir)
            + "; mkdir -p " + root.shQuote(root.tempImagesDir)
            + "; mkdir -p " + root.shQuote(root.stateDir)
        ]
        prepareProc.running = true
    }

    Process {
        id: prepareProc
        running: false
    }

    FileView {
        id: overlayFile
        path: root.statePath
        preload: true
        printErrors: false
        onLoaded: root.loadState(overlayFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
        watchChanges: true
    }

    // --- Surface -------------------------------------------------------------

    Loader {
        id: overlayLoader
        active: root.overlayOpen || root.hasPinnedWidgets

        sourceComponent: PanelWindow {
            id: overlayWindow

            screen: ShellState.activeScreen
            visible: true
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:overlay"
            // OnDemand when clickable pinned widgets exist so they can take
            // clicks/focus without stealing keyboard focus elsewhere.
            WlrLayershell.keyboardFocus: root.overlayOpen
                ? WlrKeyboardFocus.Exclusive
                : (root.clickableItems.length > 0
                    ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            mask: Region {
                item: root.overlayOpen ? overlayContent : null
                regions: root.maskRegions
            }

            HyprlandFocusGrab {
                id: grab
                windows: [overlayWindow]
                active: false
                onCleared: {
                    if (!active)
                        root.overlayOpen = false
                }
            }

            Timer {
                id: delayedGrabTimer
                interval: Theme.motion(Tokens.durationExit)
                repeat: false
                onTriggered: grab.active = root.overlayOpen
            }

            Connections {
                target: root
                function onOverlayOpenChanged() {
                    if (root.overlayOpen) {
                        delayedGrabTimer.restart()
                    } else {
                        delayedGrabTimer.stop()
                        grab.active = false
                    }
                }
            }

            OverlayContent {
                id: overlayContent
                anchors.fill: parent
                controller: root
            }
        }
    }

    IpcHandler {
        target: "overlay"

        function toggle(): void {
            root.overlayOpen = !root.overlayOpen
        }

        function open(): void {
            root.overlayOpen = true
        }

        function close(): void {
            root.overlayOpen = false
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "overlayToggle"
        description: "Toggles overlay on press"
        onPressed: root.overlayOpen = !root.overlayOpen
    }
}
