//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
//
// Files — Quickshell-native file manager (Phase 12, FILES-1…FILES-70,
// D-247…D-286). A real Hyprland application window, the settings.qml
// model (D-249, D-202): launched with `qs -p ~/.config/quickshell/shell/files.qml`
// from files-open.sh (Super+E, files.desktop, dock, FileManager1), floated
// or tiled by the "files-window" Hyprland rule (filesWindowMode, D-303). Closing the window or
// Esc quits the process — nothing runs while closed (FILES-1, FILES-66/67).
//
// Layout (FILES-2, D-261, D-300 — single pane), the settings-window anatomy:
// the header says where you are (New button, back/forward/up, breadcrumb title,
// search), the navigation sits on the window background, and one borderless
// content card holds the view bar (what is listed and how), the grid (default,
// D-259) or list, and a floating toolbar with the actions for the selection or
// the clipboard. An optional details pane (D-280) is a second card. Everything
// is built from the shell's own tokens (Theme.c.*, Tokens.js; DESIGN-2, D-121)
// and shared widgets, so it follows the palette, dark/light toggle and
// accessibility settings live.
//
// Helpers under shell/scripts/ run one-shot through Process and only while the
// window is open: files-list.py (listing/recent/trash/devices/places/scripts),
// files-ops.py (operations with NDJSON progress), files-search.py (deep
// search), files-props.py (properties + chmod), files-trash.py, files-thumb.sh
// (cached thumbnails), files-openwith.py (Open With chooser) and files-dbus.py
// (org.freedesktop.FileManager1, systemd user unit in the `files` stow
// package). Preferences live in ShellSettings/settings.json (D-283), runtime
// state in FilesState/files-state.json.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls as Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

ApplicationWindow {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string shellDir: home + "/.config/quickshell/shell"
    readonly property string scriptsDir: shellDir + "/scripts"
    readonly property string listScript: scriptsDir + "/files-list.py"
    readonly property string opsScript: scriptsDir + "/files-ops.py"
    readonly property string searchScript: scriptsDir + "/files-search.py"
    readonly property string propsScript: scriptsDir + "/files-props.py"
    readonly property string trashScript: scriptsDir + "/files-trash.py"
    readonly property string openWithScript: scriptsDir + "/files-openwith.py"
    readonly property string requestFile: home + "/.cache/files/open-request"

    readonly property int defaultWidth: 1180
    readonly property int defaultHeight: 760

    // --- Window state -----------------------------------------------------
    property string currentPath: ""
    property string specialMode: "dir" // dir | recent | trash | devices | starred | search
    property var entries: []
    property var searchResults: []
    property bool loading: false
    property string errorText: ""
    property string filterText: ""
    property bool deepMode: false
    property bool searchRunning: false
    property string searchKind: "" // "" | "files" | "folders"
    property string searchType: "" // "" | image | video | audio | document | archive | code
    property string searchScope: "folder" // folder | everywhere
    property var history: []
    property int historyIndex: -1
    property bool editingLocation: false
    property string locationText: ""
    property var selectedPaths: []
    property int focusedIndex: -1
    property int anchorIndex: -1
    property string viewMode: "grid"
    property bool sidebarVisible: true
    property var places: []
    property var devices: []
    property string pendingSelect: ""
    property string lastOpenRequest: ""
    // Quiet background poll refresh (D-294): re-lists without showing the
    // loading state or resetting the views, so icons/thumbnails never blink.
    property bool quietRefresh: false

    // Rename / new name inline bar
    property string renamingPath: ""
    property string newNameMode: "" // "" | folder | document
    property string newNameTemplate: ""
    property string newNameDefault: ""

    // Context menu
    property bool menuShown: false
    property real menuX: 0
    property real menuY: 0
    property string menuContext: "background"
    property string menuSubmenu: ""
    property string menuEntryPath: ""
    property var templates: []
    property var scripts: []

    // Notices and operations
    property string noticeText: ""
    property bool noticeVisible: false
    property bool noticeError: false
    property bool opsActive: false
    property bool opsFinished: false
    property string opsLabel: ""
    property string opsCurrent: ""
    property int opsDone: 0
    property int opsTotal: 0
    property double opsBytesDone: 0
    property double opsBytesTotal: 0
    property var opsErrors: []

    // Dialogs
    property bool settingsOpen: false
    property bool propertiesOpen: false
    property var propertiesData: ({})
    property bool conflictOpen: false
    property var pendingOp: ({})
    property bool applyAllConflicts: true
    property bool promptOpen: false
    property string promptTitle: ""
    property string promptText: ""
    property string promptMode: ""
    property var promptPayload: ({})
    property bool pickerOpen: false
    property string pickerPath: home
    property var pickerDirs: []
    property string pickerMode: ""
    property var pickerPayload: ({})
    property bool openWithOpen: false
    property var openWithEntry: null
    property var openWithApps: []
    property string openWithMime: ""
    property bool openWithRemember: false
    property bool selectGlobOpen: false

    // Clipboard (internal + freedesktop/Wayland clipboard, FILES-35/D-270)
    property string clipboardMode: "copy"
    property var clipboardPaths: []

    readonly property bool clipboardHasData: (clipboardPaths || []).length > 0
    readonly property var cutPaths: clipboardMode === "cut" ? (clipboardPaths || []) : []

    readonly property bool folderView: specialMode === "dir" || specialMode === "starred"
    readonly property var baseEntries: specialMode === "search" ? searchResults : entries
    readonly property string effectiveSortKey: ShellSettings.filesSortKey
    readonly property bool effectiveSortReverse: ShellSettings.filesSortReverse
    readonly property bool effectiveFoldersFirst: ShellSettings.filesFoldersFirst
    readonly property int gridZoomStep: FilesState.gridZoom
    readonly property int listZoomStep: FilesState.listZoom
    // Art size, minimum cell width and row height per zoom step (D-265, D-300).
    readonly property real gridArtSize: Tokens.filesGridArt[Math.max(0, Math.min(3, gridZoomStep))]
    readonly property real gridMinCell: Tokens.filesGridCellWidth[Math.max(0, Math.min(3, gridZoomStep))]
        + Tokens.gapMedium * 2
    readonly property real listRowHeight: Tokens.filesListRowHeights[Math.max(0, Math.min(3, listZoomStep))]
    readonly property real listArtSize: listRowHeight - Tokens.filesCardPadding
    // Narrow windows collapse the navigation to an icon rail.
    readonly property bool compact: root.width < Tokens.filesCompactBreakpoint
    readonly property var listColumns: ShellSettings.filesListColumns
        && ShellSettings.filesListColumns.length > 0
        ? ShellSettings.filesListColumns : ["name", "size", "modified"]
    readonly property var gridCaptions: ShellSettings.filesGridCaptions || ["name"]

    readonly property string locationLabel: {
        if (editingLocation)
            return locationText
        if (specialMode === "recent")
            return Translation.tr("Recent")
        if (specialMode === "trash")
            return Translation.tr("Trash")
        if (specialMode === "devices")
            return Translation.tr("Devices")
        if (specialMode === "starred")
            return Translation.tr("Starred")
        if (specialMode === "search")
            return Translation.tr("Search") + ": " + filterText
        return currentPath
    }

    readonly property var displayEntries: {
        var list = (root.baseEntries || []).slice()
        var q = String(root.filterText || "").trim().toLowerCase()
        if (q !== "" && !root.deepMode) {
            list = list.filter(function (e) {
                return String(e.name || "").toLowerCase().indexOf(q) >= 0
            })
        }
        if (root.specialMode === "recent") {
            list.sort(function (a, b) { return Number(b.modified || 0) - Number(a.modified || 0) })
            return list
        }
        if (root.specialMode === "devices")
            return list
        var key = root.effectiveSortKey
        var reverse = root.effectiveSortReverse
        var foldersFirst = root.effectiveFoldersFirst
        list.sort(function (a, b) {
            var aDir = a.kind === "dir" || a.kind === "volume" || a.kind === "mtp"
            var bDir = b.kind === "dir" || b.kind === "volume" || b.kind === "mtp"
            if (foldersFirst && aDir !== bDir)
                return aDir ? -1 : 1
            var av = 0
            var bv = 0
            if (key === "modified" || key === "created" || key === "accessed") {
                av = Number(a[key] || 0)
                bv = Number(b[key] || 0)
            } else if (key === "size") {
                av = Number(a.size || 0)
                bv = Number(b.size || 0)
            } else if (key === "type") {
                av = String(a.mime || "")
                bv = String(b.mime || "")
            } else {
                av = String(a.name || "").toLowerCase()
                bv = String(b.name || "").toLowerCase()
            }
            var cmp = 0
            if (typeof av === "number" && typeof bv === "number")
                cmp = av - bv
            else
                cmp = String(av).localeCompare(String(bv))
            return reverse ? -cmp : cmp
        })
        return list
    }

    readonly property var selectedEntries: {
        var sel = root.selectedPaths || []
        var out = []
        var list = root.displayEntries || []
        for (var i = 0; i < list.length; i++) {
            if (sel.indexOf(list[i].path) >= 0)
                out.push(list[i])
        }
        return out
    }
    readonly property int selectedCount: (selectedEntries || []).length
    readonly property double selectedSize: {
        var total = 0
        var list = selectedEntries || []
        for (var i = 0; i < list.length; i++)
            total += Number(list[i].size || 0)
        return total
    }
    readonly property var focusedEntry: {
        var list = displayEntries || []
        if (focusedIndex >= 0 && focusedIndex < list.length)
            return list[focusedIndex]
        return selectedCount === 1 ? selectedEntries[0] : null
    }
    readonly property var previewEntry: {
        if (selectedCount === 1)
            return selectedEntries[0]
        return focusedEntry || null
    }
    readonly property bool previewVisible: ShellSettings.filesPreviewPane
        && root.width >= Tokens.filesDetailsBreakpoint
    // The details pane falls back to the current folder.
    readonly property var detailsEntry: previewEntry ? previewEntry : ({
        name: specialMode !== "dir" ? locationLabel
            : currentPath === home ? Translation.tr("Home")
            : currentPath === "/" ? Translation.tr("System") : basename(currentPath),
        path: specialMode === "dir" ? currentPath : "",
        kind: specialMode === "dir" ? "dir" : "view",
        mime: "inode/directory", current: true
    })

    readonly property string specialSymbol: specialMode === "recent" ? "history"
        : specialMode === "trash" ? "delete" : specialMode === "starred" ? "star"
        : specialMode === "search" ? "manage_search" : "hard_drive"

    function countLabel(n) {
        return n + " " + (n === 1 ? Translation.tr("item") : Translation.tr("items"))
    }

    // "4 folders, 1 file" — the view bar summary (FILES-9).
    readonly property string summaryText: {
        var list = displayEntries || []
        if (deepMode && searchRunning)
            return Translation.tr("Searching…") + " " + countLabel(list.length)
        if (filterText !== "" || deepMode)
            return list.length + " " + (list.length === 1 ? Translation.tr("match")
                : Translation.tr("matches"))
        var dirs = list.filter(function (e) { return e.kind === "dir" }).length
        var files = list.length - dirs
        var parts = []
        if (dirs > 0)
            parts.push(dirs + " " + (dirs === 1 ? Translation.tr("folder") : Translation.tr("folders")))
        if (files > 0)
            parts.push(files + " " + (files === 1 ? Translation.tr("file") : Translation.tr("files")))
        return parts.length > 0 ? parts.join(", ") : Translation.tr("Empty")
    }

    // Short human type: "Folder", "PNG image", "Shell script" → "SH file".
    function typeLabel(entry) {
        if (!entry || entry.kind === "view")
            return ""
        if (entry.kind === "dir")
            return Translation.tr("Folder")
        var mime = String(entry.mime || "")
        var ext = extensionOf(String(entry.name || "")).replace(/^\./, "").toUpperCase()
        var noun = mime.indexOf("image/") === 0 ? Translation.tr("image")
            : mime.indexOf("video/") === 0 ? Translation.tr("video")
            : mime.indexOf("audio/") === 0 ? Translation.tr("audio")
            : isArchive(entry) ? Translation.tr("archive") : Translation.tr("file")
        return ext !== "" && ext.length <= 6 ? ext + " " + noun
            : mime !== "" ? mime : Translation.tr("File")
    }

    readonly property bool dialogOpen: settingsOpen || propertiesOpen || conflictOpen
        || promptOpen || pickerOpen || openWithOpen || selectGlobOpen

    function dismissDialog() {
        if (conflictOpen)
            pendingOp = {}
        settingsOpen = false
        propertiesOpen = false
        conflictOpen = false
        promptOpen = false
        pickerOpen = false
        openWithOpen = false
        selectGlobOpen = false
        keyHandler.forceActiveFocus()
    }

    // Header dragging (FILES-1, D-296/D-302): the Files window has no
    // server-side titlebar, so the header moves it through Hyprland's Lua
    // dispatcher, once per 16 ms frame while dragging (dragMoveTimer).
    //
    // Mouse: window-local coordinates depend on where the window is, which the
    // client never knows exactly while moves are in flight. So Hyprland
    // computes the position itself: live cursor minus the grab point. Each
    // move is absolute, so a late or lost one cannot add up to drift.
    // Touch: the cursor does not follow the finger, but Hyprland keeps touch
    // coordinates relative to the window position at touch-down, so plain
    // finger deltas are already correct.
    property real headerLastPress: 0
    // False for the second press of a double-click, which never drags.
    property bool headerDragArmed: false
    property bool headerDragging: false
    property bool headerDragTouch: false
    // Grab point in window coordinates.
    property real headerGrabX: 0
    property real headerGrabY: 0
    property real headerLatestX: 0
    property real headerLatestY: 0
    // Finger displacement already sent (touch only).
    property int headerSentX: 0
    property int headerSentY: 0

    // Run Lua in Hyprland with `w` = the Files window. Dragging only applies
    // while it is floating and not maximised. Window move animation is off
    // during the drag, otherwise the window trails behind the pointer.
    function dispatchHeaderDrag(lua, animate) {
        if (typeof Hyprland === "undefined")
            return
        Hyprland.dispatch("function() local w = hl.get_active_window(); " +
            "if not w or w.title ~= \"Files\" then w = hl.get_window(\"title:^(Files)$\") end; " +
            "if not w then return end; " +
            "hl.dispatch(hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", window = w })); " +
            "if w.floating and (w.fullscreen or 0) == 0 then " + lua + " end; " +
            (animate ? "hl.dispatch(hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", window = w })); " : "") +
            "end")
    }

    function headerPositionChanged(px, py) {
        headerLatestX = px
        headerLatestY = py
        if (!headerDragArmed || headerDragging
                || Math.abs(px - headerGrabX) + Math.abs(py - headerGrabY) < 3)
            return
        headerDragging = true
        flushHeaderDrag(false)
        dragMoveTimer.restart()
    }

    function flushHeaderDrag(last) {
        if (!headerDragging)
            return
        if (headerDragTouch) {
            var dx = Math.round(headerLatestX - headerGrabX) - headerSentX
            var dy = Math.round(headerLatestY - headerGrabY) - headerSentY
            if (dx === 0 && dy === 0 && !last)
                return
            headerSentX += dx
            headerSentY += dy
            dispatchHeaderDrag("hl.dispatch(hl.dsp.window.move({ x = " + dx +
                ", y = " + dy + ", relative = true, window = w }))", last)
        } else {
            dispatchHeaderDrag("local c = hl.get_cursor_pos(); " +
                "if c then hl.dispatch(hl.dsp.window.move({ " +
                "x = math.floor(c.x - (" + headerGrabX + ") + 0.5), " +
                "y = math.floor(c.y - (" + headerGrabY + ") + 0.5), window = w })) end", last)
        }
    }

    function endHeaderDrag() {
        dragMoveTimer.stop()
        flushHeaderDrag(true)
        headerDragging = false
    }

    // Double-click on the header toggles maximise/restore like a normal
    // titlebar (D-296).
    function toggleMaximized() {
        if (typeof Hyprland !== "undefined")
            Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" })")
    }

    // Window mode setting (D-303): switch the open window right away. How the
    // next one opens is the window rule set by files-open.sh. Hyprland floats
    // a tiled window around its tile, which can be off-screen, so floating
    // also restores the default size and centres the window.
    function applyWindowMode() {
        if (typeof Hyprland === "undefined")
            return
        var lua = ShellSettings.filesWindowMode === "tiling"
            ? "hl.dispatch(hl.dsp.window.float({ action = \"disable\", window = w }))"
            : "if not w.floating then " +
              "hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = w })); " +
              "hl.dispatch(hl.dsp.window.resize({ x = " + defaultWidth + ", y = " + defaultHeight + ", window = w })); " +
              "hl.dispatch(hl.dsp.window.center({ window = w })) end"
        Hyprland.dispatch("function() local w = hl.get_window(\"title:^(Files)$\"); " +
            "if w then " + lua + " end; end")
    }

    Connections {
        target: ShellSettings
        function onFilesWindowModeChanged() { root.applyWindowMode() }
    }

    // --- Formatting helpers ------------------------------------------------
    function formatSize(bytes) {
        var n = Number(bytes || 0)
        var units = ["B", "KiB", "MiB", "GiB", "TiB"]
        var i = 0
        while (n >= 1024 && i < units.length - 1) {
            n /= 1024
            i++
        }
        return (i === 0 ? String(n) : n.toFixed(1)) + " " + units[i]
    }

    function formatDate(epoch) {
        var t = Number(epoch || 0)
        if (t <= 0)
            return ""
        var d = new Date(t * 1000)
        var fmt = ShellSettings.filesDateFormat
        if (fmt === "relative") {
            var diff = Math.max(0, Date.now() - t * 1000)
            var mins = Math.floor(diff / 60000)
            if (mins < 1)
                return Translation.tr("just now")
            if (mins < 60)
                return mins + "m"
            var hours = Math.floor(mins / 60)
            if (hours < 24)
                return hours + "h"
            var days = Math.floor(hours / 24)
            if (days < 30)
                return days + "d"
        }
        if (fmt === "short")
            return Qt.formatDateTime(d, "yyyy-MM-dd hh:mm")
        return Qt.formatDateTime(d, "yyyy-MM-dd hh:mm")
    }

    function basename(path) {
        var p = String(path || "").replace(/\/+$/, "")
        var idx = p.lastIndexOf("/")
        return idx >= 0 ? p.slice(idx + 1) : p
    }

    function dirname(path) {
        var p = String(path || "").replace(/\/+$/, "")
        var idx = p.lastIndexOf("/")
        return idx > 0 ? p.slice(0, idx) : "/"
    }

    function parentOf(path) {
        var p = String(path || "").replace(/\/+$/, "")
        if (p === "" || p === "/")
            return "/"
        var idx = p.lastIndexOf("/")
        return idx <= 0 ? "/" : p.slice(0, idx)
    }

    function normalizePath(input) {
        var p = String(input || "").trim()
        if (p === "")
            return root.home
        p = p.replace(/\$HOME/g, root.home)
        if (p === "~")
            return root.home
        if (p.indexOf("~/") === 0)
            p = root.home + p.slice(1)
        if (p.charAt(0) !== "/" && root.specialMode === "dir")
            p = root.currentPath.replace(/\/+$/, "") + "/" + p
        return p
    }

    function fileUri(path) {
        return "file://" + encodeURI(String(path || ""))
    }

    function pathFromUri(uri) {
        var s = String(uri || "").trim()
        if (s.indexOf("file://") === 0) {
            try {
                return decodeURIComponent(s.slice(7))
            } catch (e) {
                return s.slice(7)
            }
        }
        return s
    }

    function isDir(entry) {
        return !!entry && entry.kind === "dir"
    }

    function isArchive(entry) {
        if (!entry)
            return false
        var mime = String(entry.mime || "")
        var name = String(entry.name || "")
        return /zip|compressed|tar|x-7z|x-rar|gzip|xz|zstd/.test(mime)
            || /\.(zip|tar|tar\.gz|tgz|tar\.xz|txz|tar\.zst|7z|rar|gz|xz|zst)$/i.test(name)
    }

    function extensionOf(name) {
        var s = String(name || "")
        var idx = s.lastIndexOf(".")
        if (idx <= 0)
            return ""
        return s.slice(idx)
    }

    function escapeHtml(text) {
        return String(text || "").replace(/&/g, "&amp;").replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    // --- Notices -----------------------------------------------------------
    function showNotice(text, isError) {
        noticeText = String(text || "")
        noticeError = !!isError
        noticeVisible = noticeText !== ""
        if (!isError)
            noticeTimer.restart()
    }

    // --- Navigation --------------------------------------------------------
    function recordHistory() {
        var loc = { path: root.currentPath, mode: root.specialMode }
        if (root.historyIndex >= 0 && root.historyIndex < root.history.length) {
            var current = root.history[root.historyIndex]
            if (current.path === loc.path && current.mode === loc.mode)
                return
        }
        var trimmed = (root.history || []).slice(0, root.historyIndex + 1)
        trimmed.push(loc)
        root.history = trimmed
        root.historyIndex = trimmed.length - 1
    }

    function navigate(path, mode, pushHistory) {
        var m = String(mode || "dir")
        selectedPaths = []
        focusedIndex = -1
        anchorIndex = -1
        editingLocation = false
        if (m !== "dir") {
            specialMode = m
            currentPath = m
            filterText = ""
            deepMode = m === "search"
            if (pushHistory !== false)
                recordHistory()
            loadLocation()
            return
        }
        var target = normalizePath(path)
        deepMode = false
        specialMode = "dir"
        currentPath = target
        filterText = ""
        if (pushHistory !== false)
            recordHistory()
        loadLocation()
    }

    function loadLocation(quiet) {
        quietRefresh = quiet === true
        if (specialMode === "search") {
            startDeepSearch()
            return
        }
        if (listProc.running) {
            listProc.running = false
        }
        if (quietRefresh !== true)
            loading = true
        errorText = quietRefresh === true ? errorText : ""
        if (specialMode === "recent") {
            listProc.command = ["python3", listScript, "--recent"]
        } else if (specialMode === "trash") {
            listProc.command = ["python3", listScript, "--trash"]
        } else if (specialMode === "devices") {
            listProc.command = ["python3", listScript, "--devices"]
        } else if (specialMode === "starred") {
            var args = ["python3", listScript, "--paths"]
            var starred = FilesState.starred || []
            if (starred.length === 0) {
                entries = []
                loading = false
                return
            }
            listProc.command = args.concat(starred)
        } else {
            var cmd = ["python3", listScript]
            if (ShellSettings.filesShowHidden)
                cmd.push("--hidden")
            cmd.push(currentPath)
            listProc.command = cmd
        }
        listProc.running = true
    }

    function applyListing(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || "{}"))
        } catch (e) {
            parsed = null
        }
        if (!parsed || typeof parsed !== "object") {
            errorText = Translation.tr("Could not read the folder listing")
            entries = []
            loading = false
            return
        }
        errorText = String(parsed.error || "")
        if (specialMode === "dir" && parsed.path)
            currentPath = String(parsed.path)
        var list = Array.isArray(parsed.entries) ? parsed.entries : []
        if (specialMode === "recent") {
            var removed = FilesState.recentRemoved || []
            list = list.filter(function (e) { return removed.indexOf(e.path) < 0 })
        }
        // Polling (D-294): only replace the model when the listing actually
        // changed — re-assigning an equal array resets the GridView/ListView
        // delegates and makes every icon/thumbnail reload and blink.
        var listJson = JSON.stringify(list)
        var unchanged = listJson === JSON.stringify(entries || [])
            && root.quietRefresh === true
        if (!unchanged) {
            entries = list
            if (specialMode === "devices")
                devices = list
        }
        if (unchanged) {
            loading = false
            quietRefresh = false
            return
        }
        // Restore selection after navigating to an item from search/recent.
        var keep = []
        var sel = selectedPaths || []
        for (var i = 0; i < list.length; i++) {
            if (sel.indexOf(list[i].path) >= 0)
                keep.push(list[i].path)
        }
        selectedPaths = keep
        if (pendingSelect !== "") {
            for (var j = 0; j < displayEntries.length; j++) {
                if (displayEntries[j].path === pendingSelect) {
                    selectedPaths = [pendingSelect]
                    focusedIndex = j
                    anchorIndex = j
                    break
                }
            }
            pendingSelect = ""
        }
        if (focusedIndex >= displayEntries.length)
            focusedIndex = displayEntries.length - 1
        loading = false
        quietRefresh = false
    }

    function refresh() {
        if (deepMode || specialMode === "search") {
            startDeepSearch()
            return
        }
        loadLocation()
    }

    function refreshQuiet() {
        if (listProc.running || loading)
            return
        if (specialMode === "search")
            return
        loadLocation(true)
    }

    function refreshPlaces() {
        if (placesProc.running)
            return
        placesProc.running = true
    }

    function refreshDevices() {
        if (!ShellSettings.filesSidebarDevices)
            return
        if (devicesProc.running)
            return
        devicesProc.command = ["python3", listScript, "--devices"]
        devicesProc.running = true
    }

    function goBack() {
        if (historyIndex <= 0)
            return
        historyIndex -= 1
        var loc = history[historyIndex]
        currentPath = loc.mode === "dir" ? loc.path : loc.mode
        specialMode = loc.mode
        selectedPaths = []
        focusedIndex = -1
        loadLocation()
    }

    function goForward() {
        if (historyIndex >= history.length - 1)
            return
        historyIndex += 1
        var loc = history[historyIndex]
        currentPath = loc.mode === "dir" ? loc.path : loc.mode
        specialMode = loc.mode
        selectedPaths = []
        focusedIndex = -1
        loadLocation()
    }

    function goUp() {
        if (specialMode !== "dir")
            return
        navigate(parentOf(currentPath), "dir")
    }

    function goHome() {
        navigate(home, "dir")
    }

    function beginLocationEdit() {
        if (specialMode !== "dir")
            return
        locationText = currentPath
        locationField.text = currentPath
        editingLocation = true
        locationField.forceActiveFocus()
        locationField.selectAll()
    }

    function commitLocation() {
        var target = normalizePath(locationField.text)
        editingLocation = false
        navigate(target, "dir")
        keyHandler.forceActiveFocus()
    }

    function cancelLocation() {
        editingLocation = false
        keyHandler.forceActiveFocus()
    }

    // --- Devices / volumes / MTP -------------------------------------------
    function handleDevice(entry) {
        if (!entry)
            return
        if (entry.kind === "mtp") {
            mountProc.command = ["bash", "-c",
                "gio mount '" + String(entry.path).replace(/'/g, "'\\''")
                + "' >/dev/null 2>&1; ls -d \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/gvfs/mtp:\"* 2>/dev/null | head -n 1"]
            mountProc.target = entry
            mountProc.running = true
            return
        }
        if (entry.kind === "volume") {
            if (entry.mounted && entry.mountpoint) {
                navigate(String(entry.mountpoint), "dir")
                return
            }
            mountProc.command = ["bash", "-c",
                "udisksctl mount -b '" + String(entry.device || entry.path).replace(/'/g, "'\\''")
                + "' 2>&1"]
            mountProc.target = entry
            mountProc.running = true
        }
    }

    function deviceUnmount(entry) {
        if (!entry || entry.kind !== "volume")
            return
        if (!entry.mounted) {
            handleDevice(entry)
            return
        }
        mountProc.command = ["bash", "-c",
            "udisksctl unmount -b '" + String(entry.device || entry.path).replace(/'/g, "'\\''")
            + "' 2>&1"]
        mountProc.target = entry
        mountProc.running = true
    }

    function deviceEject(entry) {
        if (!entry || entry.kind !== "volume")
            return
        mountProc.command = ["bash", "-c",
            "udisksctl power-off -b '" + String(entry.device || entry.path).replace(/'/g, "'\\''")
            + "' 2>&1"]
        mountProc.target = entry
        mountProc.running = true
    }

    // --- Open / activate ---------------------------------------------------
    function openEntry(entry) {
        if (!entry)
            return
        if (specialMode === "trash") {
            showNotice(Translation.tr("Restore or delete items from Trash using the context menu"), false)
            return
        }
        if (specialMode === "device")
            return
        if (specialMode === "devices") {
            handleDevice(entry)
            return
        }
        if (entry.kind === "volume" || entry.kind === "mtp" || entry.kind === "device") {
            handleDevice(entry)
            return
        }
        if (entry.kind === "dir" || entry.kind === "place") {
            navigate(String(entry.path || ""), "dir")
            return
        }
        if (entry.missing) {
            showNotice(Translation.tr("The file no longer exists") + ": " + entry.path, true)
            return
        }
        if (specialMode === "search") {
            // FILES-50: opening a result navigates to its folder.
            pendingSelect = String(entry.path || "")
            navigate(dirname(entry.path), "dir")
            return
        }
        Quickshell.execDetached(["xdg-open", String(entry.path || "")])
    }

    function openItemLocation(entry) {
        if (!entry)
            return
        var path = entry.original ? String(entry.original) : String(entry.path || "")
        pendingSelect = path
        navigate(dirname(path), "dir")
    }

    function openInTerminal(dir) {
        var cmd = String(ShellSettings.filesTerminalCommand || "foot -d").split(/\s+/)
        var args = []
        for (var i = 0; i < cmd.length; i++) {
            if (cmd[i] !== "")
                args.push(cmd[i])
        }
        if (args.length === 0)
            args = ["foot", "-d"]
        args.push(String(dir || root.currentPath || root.home))
        Quickshell.execDetached(args)
    }

    function copyText(text) {
        copyTextProc.pending = String(text || "")
        copyTextProc.running = true
    }

    function copyPaths(paths) {
        copyText(paths.join("\n"))
        showNotice(Translation.tr("Path copied to the clipboard"), false)
    }

    function setWallpaper(path) {
        Quickshell.execDetached(["bash", home + "/.config/hypr/scripts/theme-apply.sh", String(path || "")])
    }

    // --- Clipboard ---------------------------------------------------------
    function setClipboard(mode, paths) {
        var list = (paths || []).slice()
        clipboardMode = mode === "cut" ? "cut" : "copy"
        clipboardPaths = list
        var lines = [clipboardMode]
        for (var i = 0; i < list.length; i++)
            lines.push(fileUri(list[i]))
        wlCopyProc.pending = lines.join("\n") + "\n"
        wlCopyProc.running = true
    }

    function clearClipboard() {
        clipboardPaths = []
        clipboardMode = "copy"
    }

    function readExternalClipboard() {
        if (externalClipboardProc.running)
            return
        externalClipboardProc.running = true
    }

    function pasteInto(dest) {
        var d = String(dest || "")
        if (d === "")
            return
        if ((clipboardPaths || []).length === 0) {
            pendingPasteDest = d
            readExternalClipboard()
            return
        }
        if (clipboardMode === "cut") {
            runCopyWithPreflight("move", d, clipboardPaths.slice(), { clearClipboard: true })
        } else {
            runCopyWithPreflight("copy", d, clipboardPaths.slice(), {})
        }
    }

    property string pendingPasteDest: ""

    function pasteLinkInto(dest) {
        var d = String(dest || "")
        if ((clipboardPaths || []).length === 0)
            return
        for (var i = 0; i < clipboardPaths.length; i++) {
            runOps("link", ["--src", clipboardPaths[i], "--dest", d])
        }
    }

    // --- Selection ---------------------------------------------------------
    function isSelected(path) {
        return (selectedPaths || []).indexOf(String(path || "")) >= 0
    }

    function handleClick(index, modifiers) {
        var list = displayEntries || []
        if (index < 0 || index >= list.length)
            return
        var entry = list[index]
        focusedIndex = index
        revealTimer.restart()
        var ctrl = (modifiers & Qt.ControlModifier) !== 0
        var shift = (modifiers & Qt.ShiftModifier) !== 0
        if (shift && anchorIndex >= 0) {
            var from = Math.min(anchorIndex, index)
            var to = Math.max(anchorIndex, index)
            var sel = []
            for (var i = from; i <= to; i++)
                sel.push(list[i].path)
            selectedPaths = sel
        } else if (ctrl) {
            var current = (selectedPaths || []).slice()
            var pos = current.indexOf(entry.path)
            if (pos >= 0)
                current.splice(pos, 1)
            else
                current.push(entry.path)
            selectedPaths = current
            anchorIndex = index
        } else {
            selectedPaths = [entry.path]
            anchorIndex = index
            if (ShellSettings.filesSingleClickOpen)
                openEntry(entry)
        }
    }

    function handleDoubleClick(index) {
        var list = displayEntries || []
        if (index >= 0 && index < list.length && !ShellSettings.filesSingleClickOpen)
            openEntry(list[index])
    }

    function selectAll() {
        var list = displayEntries || []
        var sel = []
        for (var i = 0; i < list.length; i++)
            sel.push(list[i].path)
        selectedPaths = sel
    }

    function invertSelection() {
        var list = displayEntries || []
        var sel = []
        for (var i = 0; i < list.length; i++) {
            if (!isSelected(list[i].path))
                sel.push(list[i].path)
        }
        selectedPaths = sel
    }

    function selectByGlob(pattern) {
        var p = String(pattern || "")
        if (p === "")
            return
        var regexSource = "^" + p.replace(/[.+^${}()|[\]\\]/g, "\\$&")
            .replace(/\*/g, ".*").replace(/\?/g, ".") + "$"
        var re = null
        try {
            re = new RegExp(regexSource, "i")
        } catch (e) {
            re = null
        }
        if (!re)
            return
        var list = displayEntries || []
        var sel = []
        for (var i = 0; i < list.length; i++) {
            if (re.test(String(list[i].name || "")))
                sel.push(list[i].path)
        }
        selectedPaths = sel
    }

    function clearSelection() {
        selectedPaths = []
        focusedIndex = -1
        anchorIndex = -1
    }

    function focusEntryAt(index) {
        var list = displayEntries || []
        if (list.length === 0) {
            focusedIndex = -1
            return
        }
        var idx = Math.max(0, Math.min(list.length - 1, index))
        focusedIndex = idx
        selectedPaths = [list[idx].path]
        anchorIndex = idx
        ensureVisible(idx)
    }

    function moveFocus(delta) {
        var list = displayEntries || []
        if (list.length === 0)
            return
        var start = focusedIndex < 0 ? 0 : focusedIndex + delta
        focusEntryAt(start)
    }

    function pageSize() {
        if (viewMode === "grid") {
            var rows = Math.max(1, Math.floor(Math.max(1, gridView.height) / gridView.cellHeight))
            return Math.max(1, gridColumns() * (rows - 1))
        }
        return Math.max(1, Math.floor(Math.max(1, listView.height) / listRowHeight) - 1)
    }

    function gridColumns() {
        return Math.max(1, Math.floor(Math.max(1, gridView.width) / gridMinCell))
    }

    // Keyboard focus scrolls its item into view, clear of the floating toolbar.
    function ensureVisible(index) {
        var grid = viewMode === "grid"
        var view = grid ? gridView : listView
        var rowHeight = grid ? gridView.cellHeight : listRowHeight + Tokens.gapTiny
        var top = (grid ? Math.floor(index / gridColumns()) : index) * rowHeight
        var visibleHeight = view.height - Tokens.filesToolbarClearance
        var target = view.contentY
        if (top < view.contentY)
            target = top
        else if (top + rowHeight > view.contentY + visibleHeight)
            target = Math.max(0, top + rowHeight - visibleHeight)
        if (target === view.contentY)
            return
        scrollAnim.stop()
        scrollAnim.target = view
        scrollAnim.to = target
        scrollAnim.start()
    }

    NumberAnimation {
        id: scrollAnim
        property: "contentY"
        duration: Theme.motion(Tokens.durationEffects)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveStandardDecel
    }

    // After a click the floating toolbar may cover the item: scroll it clear,
    // but only once a double-click can no longer land on the wrong item.
    Timer {
        id: revealTimer
        interval: 450
        onTriggered: {
            if (root.focusedIndex >= 0 && !root.menuShown)
                root.ensureVisible(root.focusedIndex)
        }
    }

    // Select every item touching a rectangle in view content coordinates.
    function selectInRect(x0, y0, x1, y1) {
        var list = displayEntries || []
        var grid = viewMode === "grid"
        var cols = grid ? gridColumns() : 1
        var w = grid ? gridView.cellWidth : listView.width
        var h = grid ? gridView.cellHeight : listRowHeight + Tokens.gapTiny
        var sel = []
        for (var i = 0; i < list.length; i++) {
            var cx = (i % cols) * w
            var cy = Math.floor(i / cols) * h
            if (cx < x1 && cx + w > x0 && cy < y1 && cy + h > y0)
                sel.push(list[i].path)
        }
        selectedPaths = sel
    }

    // --- Context menu ------------------------------------------------------
    function openMenu(context, x, y, entryPath) {
        menuContext = context
        menuSubmenu = ""
        menuEntryPath = entryPath || ""
        menuX = x
        menuY = y
        menuShown = true
    }

    function closeMenu() {
        menuShown = false
        menuSubmenu = ""
        keyHandler.forceActiveFocus()
    }

    function menuEntry() {
        var list = displayEntries || []
        if (menuEntryPath !== "") {
            for (var i = 0; i < list.length; i++) {
                if (list[i].path === menuEntryPath)
                    return list[i]
            }
            var devs = devices || []
            for (var d = 0; d < devs.length; d++) {
                if (devs[d].path === menuEntryPath)
                    return devs[d]
            }
            if (menuContext === "bookmark" || menuContext === "sidebar" || menuContext === "trash") {
                return {
                    name: basename(menuEntryPath), path: menuEntryPath, kind: "dir",
                    mime: "inode/directory", size: 0, modified: 0, missing: false
                }
            }
        }
        return focusedEntry
    }

    function loadTemplates() {
        templates = []
        templatesProc.command = ["bash", "-c",
            "mkdir -p \"$HOME/Templates\" && python3 '" + listScript + "' \"$HOME/Templates\""]
        templatesProc.running = true
    }

    function loadScripts() {
        scripts = []
        scriptsProc.command = ["python3", listScript, "--scripts"]
        scriptsProc.running = true
    }

    function buildMenuItems() {
        var items = []
        var selected = selectedEntries || []
        var entry = menuEntry()
        var single = selected.length === 1 ? selected[0] : null
        var inTrash = specialMode === "trash"
        var inRecent = specialMode === "recent"
        var add = function (id, label, icon, enabled, submenu, extra) {
            items.push({
                id: id, label: label, icon: icon || "",
                enabled: enabled === undefined || !!enabled, submenu: submenu || "",
                separator: false, checked: !!(extra && extra.checked),
                danger: !!(extra && extra.danger)
            })
        }
        var addSort = function (key, label, icon) {
            add("sort:" + key, label, icon, true, "", { checked: effectiveSortKey === key })
        }
        var sep = function () { items.push({ separator: true, id: "sep", label: "" }) }

        if (menuSubmenu === "templates") {
            add("back", Translation.tr("Back"), "arrow_back")
            if (templates.length === 0)
                add("noop", Translation.tr("No templates"), "note", false)
            for (var t = 0; t < templates.length; t++) {
                add("newdoc:" + templates[t].path, String(templates[t].name), "description")
            }
            return items
        }
        if (menuSubmenu === "compress") {
            add("back", Translation.tr("Back"), "arrow_back")
            add("compress:zip", "ZIP (.zip)", "folder_zip")
            add("compress:tar.gz", "TAR GZ (.tar.gz)", "folder_zip")
            add("compress:tar.xz", "TAR XZ (.tar.xz)", "folder_zip")
            add("compress:tar.zst", "TAR ZST (.tar.zst)", "folder_zip")
            add("compress:7z", "7Z (.7z)", "folder_zip")
            return items
        }
        if (menuSubmenu === "scripts") {
            add("back", Translation.tr("Back"), "arrow_back")
            if (scripts.length === 0)
                add("noop", Translation.tr("No scripts in ~/.local/share/files/scripts"), "note", false)
            for (var s = 0; s < scripts.length; s++)
                add("script:" + scripts[s].path, String(scripts[s].name), "terminal")
            return items
        }

        if (menuContext === "new") {
            add("new:folder", Translation.tr("New Folder…"), "create_new_folder")
            add("newdoc:open", Translation.tr("New Document"), "note_add", true, "templates")
            return items
        }

        if (menuContext === "sort") {
            addSort("name", Translation.tr("Name"), "sort_by_alpha")
            addSort("modified", Translation.tr("Modified"), "schedule")
            addSort("size", Translation.tr("Size"), "database")
            addSort("type", Translation.tr("Type"), "category")
            sep()
            add("toggle-sort-reverse", Translation.tr("Reverse order"), "swap_vert",
                true, "", { checked: effectiveSortReverse })
            add("toggle-folders-first", Translation.tr("Folders first"), "folder",
                true, "", { checked: effectiveFoldersFirst })
            return items
        }

        if (menuContext === "view") {
            add("zoom-in", Translation.tr("Zoom in"), "zoom_in")
            add("zoom-out", Translation.tr("Zoom out"), "zoom_out")
            add("zoom-reset", Translation.tr("Reset zoom"), "restart_alt")
            sep()
            add("toggle-hidden", Translation.tr("Hidden files"), "visibility",
                true, "", { checked: ShellSettings.filesShowHidden })
            add("toggle-sidebar", Translation.tr("Sidebar"), "left_panel_open",
                true, "", { checked: sidebarVisible })
            add("toggle-preview", Translation.tr("Details pane"), "right_panel_open",
                true, "", { checked: ShellSettings.filesPreviewPane })
            sep()
            add("refresh", Translation.tr("Refresh"), "refresh")
            add("open-settings", Translation.tr("Settings"), "settings")
            return items
        }

        if (menuContext === "background" || menuContext === "sidebar"
            || menuContext === "trash" || menuContext === "bookmark"
            || menuContext === "device") {
            if (menuContext === "background") {
                add("new:folder", Translation.tr("New Folder…"), "create_new_folder")
                add("newdoc:open", Translation.tr("New Document"), "note_add", true, "templates")
                sep()
                add("paste", Translation.tr("Paste"), "content_paste", clipboardHasData)
                add("paste-link", Translation.tr("Paste as Link"), "link", clipboardHasData)
                sep()
                add("select-all", Translation.tr("Select All"), "select_all")
                add("terminal", Translation.tr("Open in Terminal"), "terminal")
                if (specialMode === "trash")
                    add("empty-trash", Translation.tr("Empty Trash"), "delete_forever", true, "", { danger: true })
                add("bg-props", Translation.tr("Properties"), "info")
                return items
            }
            if (menuContext !== "device") {
                add("open", Translation.tr("Open"), "folder_open")
                if (menuContext !== "trash")
                    add("terminal-item", Translation.tr("Open in Terminal"), "terminal")
                sep()
            }
            if (menuContext === "trash")
                add("empty-trash", Translation.tr("Empty Trash"), "delete_forever", true, "", { danger: true })
            if (menuContext === "bookmark") {
                add("remove-bookmark", Translation.tr("Remove bookmark"), "bookmark_remove")
            }
            if (menuContext === "device") {
                add("device-mount", Translation.tr("Mount / Open"), "hard_drive")
                add("device-unmount", Translation.tr("Unmount"), "eject")
                add("device-eject", Translation.tr("Eject"), "power_settings_new")
            }
            return items
        }

        // Item context menu (FILES-28, D-267) — items hide when not applicable.
        add("open", inTrash ? Translation.tr("Open") : Translation.tr("Open"), "open_in_new", !inTrash)
        add("openwith", Translation.tr("Open With…"), "apps", !inTrash && single && single.kind === "file")
        add("terminal-item", Translation.tr("Open in Terminal"), "terminal",
            !inTrash && ((single && single.kind === "dir") || (selected.length === 0 && specialMode === "dir")))
        add("open-location", Translation.tr("Open Item Location"), "folder_open",
            !!single && specialMode !== "dir" && !inTrash)
        sep()
        add("copy-path", Translation.tr("Copy Path"), "conversion_path", selected.length > 0)
        add("copy", Translation.tr("Copy"), "content_copy", selected.length > 0 && !inTrash)
        add("cut", Translation.tr("Cut"), "content_cut", selected.length > 0 && !inTrash)
        add("paste-into", Translation.tr("Paste Into Folder"), "content_paste",
            clipboardHasData && single && single.kind === "dir")
        add("copy-to", Translation.tr("Copy To…"), "folder_copy", selected.length > 0 && !inTrash)
        add("move-to", Translation.tr("Move To…"), "drive_file_move", selected.length > 0 && !inTrash)
        sep()
        add("rename", Translation.tr("Rename…"), "edit", single && specialMode === "dir")
        add("create-link", Translation.tr("Create Link"), "link", single && !inTrash)
        add("compress", Translation.tr("Compress…"), "folder_zip", selected.length > 0 && !inTrash, "compress")
        add("extract-here", Translation.tr("Extract Here"), "unarchive", single && isArchive(single) && !inTrash)
        add("extract-to", Translation.tr("Extract To…"), "drive_file_move", single && isArchive(single) && !inTrash)
        sep()
        var isImageItem = single && /^image\//.test(String(single.mime || ""))
        add("wallpaper", Translation.tr("Set as Wallpaper"), "wallpaper", isImageItem && !inTrash)
        add("star", single && FilesState.isStarred(single.path)
            ? Translation.tr("Unstar") : Translation.tr("Star"), "star", !!single)
        sep()
        add("trash", Translation.tr("Move to Trash"), "delete",
            selected.length > 0 && !inTrash, "", { danger: true })
        add("delete-perm", Translation.tr("Delete Permanently"), "delete_forever",
            selected.length > 0, "", { danger: true })
        add("restore", Translation.tr("Restore from Trash"), "restore_from_trash", inTrash && selected.length > 0)
        add("remove-recent", Translation.tr("Remove from Recent"), "history_toggle_off",
            inRecent && selected.length > 0)
        sep()
        add("props", Translation.tr("Properties"), "info", selected.length > 0 || !!single)
        add("scripts", Translation.tr("Scripts"), "code_blocks", true, "scripts")
        // Actions that do not apply are left out, not greyed (D-267).
        return items.filter(function (item) { return item.separator || item.enabled })
    }

    function triggerMenu(id) {
        var action = String(id || "")
        if (action === "back") {
            menuSubmenu = ""
            return
        }
        if (action === "noop" || action === "sep")
            return
        if (action === "newdoc:open") {
            menuSubmenu = "templates"
            loadTemplates()
            return
        }
        if (action === "compress") {
            menuSubmenu = "compress"
            return
        }
        if (action === "scripts") {
            menuSubmenu = "scripts"
            loadScripts()
            return
        }
        if (action.indexOf("newdoc:") === 0) {
            var tpl = action.slice(7)
            closeMenu()
            showNewName("document", basename(tpl), tpl)
            return
        }
        if (action.indexOf("compress:") === 0) {
            var fmt = action.slice(9)
            closeMenu()
            openCompressPrompt(fmt)
            return
        }
        if (action.indexOf("script:") === 0) {
            var scriptPath = action.slice(7)
            var args = (selectedEntries || []).map(function (e) { return e.path })
            if (scriptPath.endsWith(".sh"))
                Quickshell.execDetached(["bash", scriptPath].concat(args))
            else
                Quickshell.execDetached([scriptPath].concat(args))
            closeMenu()
            return
        }
        if (action.indexOf("sort:") === 0) {
            var key = action.slice(5)
            setSort(key)
            closeMenu()
            return
        }
        if (action.indexOf("device:") === 0 || action === "device-mount"
            || action === "device-unmount" || action === "device-eject") {
            var dev = menuEntry()
            if (action === "device-unmount")
                deviceUnmount(dev)
            else if (action === "device-eject")
                deviceEject(dev)
            else if (dev)
                handleDevice(dev)
            closeMenu()
            return
        }
        closeMenu()
        switch (action) {
        case "new:folder":
            showNewName("folder", "")
            break
        case "paste":
            pasteInto(currentPath)
            break
        case "paste-link":
            pasteLinkInto(currentPath)
            break
        case "select-all":
            selectAll()
            break
        case "terminal":
            openInTerminal(currentPath)
            break
        case "bg-props":
            openProperties([currentPath])
            break
        case "open":
            openEntry(menuEntry())
            break
        case "openwith":
            if (menuEntry())
                openOpenWith(menuEntry())
            break
        case "terminal-item": {
            var target = menuEntry()
            openInTerminal(target && target.kind === "dir" ? target.path : currentPath)
            break
        }
        case "open-location":
            openItemLocation(menuEntry())
            break
        case "copy-path": {
            var paths = (selectedEntries || []).map(function (e) { return e.path })
            if (paths.length === 0 && menuEntry())
                paths = [menuEntry().path]
            copyPaths(paths)
            break
        }
        case "copy": {
            var pathsCopy = (selectedEntries || []).map(function (e) { return e.path })
            setClipboard("copy", pathsCopy)
            break
        }
        case "cut": {
            var pathsCut = (selectedEntries || []).map(function (e) { return e.path })
            setClipboard("cut", pathsCut)
            break
        }
        case "paste-into": {
            var folder = menuEntry()
            if (folder)
                pasteInto(folder.path)
            break
        }
        case "copy-to":
            openPicker("copy", {}, (selectedEntries || []).map(function (e) { return e.path }))
            break
        case "move-to":
            openPicker("move", {}, (selectedEntries || []).map(function (e) { return e.path }))
            break
        case "rename": {
            var renameEntry = (selectedEntries || [])[0]
            if (renameEntry)
                startRename(renameEntry)
            break
        }
        case "create-link": {
            var linkEntry = (selectedEntries || [])[0]
            if (linkEntry)
                runOps("link", ["--src", linkEntry.path, "--dest", currentPath])
            break
        }
        case "extract-here": {
            var arch = (selectedEntries || [])[0]
            if (arch)
                runOps("extract", ["--archive", arch.path, "--dest", dirname(arch.path)])
            break
        }
        case "extract-to": {
            var archTo = (selectedEntries || [])[0]
            if (archTo)
                openPicker("extract", { archive: archTo.path }, [])
            break
        }
        case "wallpaper": {
            var img = (selectedEntries || [])[0]
            if (img)
                setWallpaper(img.path)
            break
        }
        case "star": {
            var starEntry = (selectedEntries || [])[0]
            if (starEntry)
                FilesState.toggleStar(starEntry.path)
            break
        }
        case "trash":
            requestTrash()
            break
        case "delete-perm":
            requestDeletePermanent()
            break
        case "restore":
            restoreTrashSelection()
            break
        case "remove-recent": {
            var rec = (selectedEntries || [])
            for (var r = 0; r < rec.length; r++)
                FilesState.hideRecent(rec[r].path)
            clearSelection()
            refresh()
            break
        }
        case "empty-trash":
            root.emptyTrash()
            break
        case "props": {
            var propPaths = (selectedEntries || []).map(function (e) { return e.path })
            if (propPaths.length === 0 && menuEntry())
                propPaths = [menuEntry().path]
            if (propPaths.length === 0 && specialMode === "dir")
                propPaths = [currentPath]
            openProperties(propPaths)
            break
        }
        case "toggle-sort-reverse":
            toggleSortReverse()
            break
        case "toggle-folders-first":
            toggleFoldersFirst()
            break
        case "zoom-in":
            zoomBy(1)
            break
        case "zoom-out":
            zoomBy(-1)
            break
        case "zoom-reset":
            zoomReset()
            break
        case "toggle-hidden":
            toggleHidden()
            break
        case "toggle-sidebar":
            sidebarVisible = !sidebarVisible
            break
        case "toggle-preview":
            ShellSettings.setFilesSetting("filesPreviewPane", !ShellSettings.filesPreviewPane)
            break
        case "refresh":
            refresh()
            break
        case "open-settings":
            settingsOpen = true
            break
        case "remove-bookmark":
            if (menuEntry() && FilesState.isBookmarked(menuEntry().path))
                FilesState.removeBookmark(menuEntry().path)
            break
        }
    }

    function openItemMenu(index, x, y) {
        var list = displayEntries || []
        if (index < 0 || index >= list.length)
            return
        if (!isSelected(list[index].path)) {
            focusedIndex = index
            selectedPaths = [list[index].path]
            anchorIndex = index
        }
        openMenu("item", x, y, list[index].path)
    }

    // --- Sorting / view / zoom ---------------------------------------------
    function setSort(key) {
        var reverse = false
        if (ShellSettings.filesSortKey === key)
            reverse = !ShellSettings.filesSortReverse
        ShellSettings.setFilesSetting("filesSortKey", key)
        ShellSettings.setFilesSetting("filesSortReverse", reverse)
        FilesState.setSort(key, reverse, ShellSettings.filesFoldersFirst)
    }

    function toggleSortReverse() {
        ShellSettings.setFilesSetting("filesSortReverse", !ShellSettings.filesSortReverse)
        FilesState.setSort(ShellSettings.filesSortKey, ShellSettings.filesSortReverse,
            ShellSettings.filesFoldersFirst)
    }

    function toggleFoldersFirst() {
        ShellSettings.setFilesSetting("filesFoldersFirst", !ShellSettings.filesFoldersFirst)
        FilesState.setSort(ShellSettings.filesSortKey, ShellSettings.filesSortReverse,
            ShellSettings.filesFoldersFirst)
    }

    function setViewMode(mode) {
        viewMode = mode === "list" ? "list" : "grid"
        FilesState.setLastView(viewMode)
    }

    function zoomBy(delta) {
        if (viewMode === "list")
            FilesState.setZoom("list", FilesState.listZoom + delta)
        else
            FilesState.setZoom("grid", FilesState.gridZoom + delta)
    }

    function zoomReset() {
        FilesState.setZoom(viewMode, 1)
    }

    function toggleHidden() {
        ShellSettings.setFilesSetting("filesShowHidden", !ShellSettings.filesShowHidden)
        refresh()
    }

    function visibleColumnCount() {
        return listColumns.length
    }

    function columnWeight(key) {
        switch (key) {
        case "name": return 3
        case "size": return 1
        case "modified": return 1.6
        case "type": return 1.4
        case "owner": return 1
        case "group": return 1
        case "permissions": return 1.2
        case "mime": return 1.6
        case "location": return 2
        case "accessed": return 1.6
        case "created": return 1.6
        default: return 1
        }
    }

    function columnLabel(key) {
        switch (key) {
        case "name": return Translation.tr("Name")
        case "size": return Translation.tr("Size")
        case "modified": return Translation.tr("Modified")
        case "type": return Translation.tr("Type")
        case "owner": return Translation.tr("Owner")
        case "group": return Translation.tr("Group")
        case "permissions": return Translation.tr("Permissions")
        case "mime": return Translation.tr("MIME type")
        case "location": return Translation.tr("Location")
        case "accessed": return Translation.tr("Accessed")
        case "created": return Translation.tr("Created")
        default: return key
        }
    }

    function columnValue(entry, key) {
        if (!entry)
            return ""
        switch (key) {
        case "size": return entry.kind === "dir" ? "" : formatSize(entry.size)
        case "modified": return formatDate(entry.modified)
        case "accessed": return formatDate(entry.accessed)
        case "created": return formatDate(entry.created)
        case "type": return entry.kind === "dir" ? Translation.tr("Folder") : String(entry.mime || "")
        case "owner": return String(entry.owner || "")
        case "group": return String(entry.group || "")
        case "permissions": return String(entry.permissions || "")
        case "mime": return String(entry.mime || "")
        case "location": return entry.original ? String(entry.original) : dirname(entry.path)
        default: return String(entry.name || "")
        }
    }

    // --- Rename / new item -------------------------------------------------
    function startRename(entry) {
        if (!entry || specialMode !== "dir")
            return
        renamingPath = String(entry.path || "")
        keyHandler.forceActiveFocus()
    }

    function commitRename(entry, newName) {
        var name = String(newName || "").trim()
        renamingPath = ""
        if (name === "" || name === entry.name) {
            keyHandler.forceActiveFocus()
            return
        }
        if (name.indexOf("/") >= 0 || name === "." || name === "..") {
            showNotice(Translation.tr("Invalid name"), true)
            keyHandler.forceActiveFocus()
            return
        }
        var list = displayEntries || []
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === name && list[i].path !== entry.path) {
                showNotice(Translation.tr("A file with that name already exists") + ": " + name, true)
                keyHandler.forceActiveFocus()
                return
            }
        }
        runOps("rename", ["--src", entry.path, "--name", name])
    }

    function cancelRename() {
        renamingPath = ""
        keyHandler.forceActiveFocus()
    }

    function showNewName(mode, defaultName, template) {
        newNameMode = mode
        newNameDefault = defaultName || ""
        newNameTemplate = template || ""
        newNameField.text = defaultName || ""
        newNameBar.visible = true
        newNameField.forceActiveFocus()
        newNameField.selectAll()
    }

    function cancelNewName() {
        newNameMode = ""
        newNameBar.visible = false
        keyHandler.forceActiveFocus()
    }

    function commitNewName() {
        var name = String(newNameField.text || "").trim()
        if (name === "" || name.indexOf("/") >= 0 || name === "." || name === "..") {
            showNotice(Translation.tr("Invalid name"), true)
            return
        }
        var list = displayEntries || []
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === name) {
                showNotice(Translation.tr("A file with that name already exists") + ": " + name, true)
                return
            }
        }
        var mode = newNameMode
        var tpl = newNameTemplate
        newNameMode = ""
        newNameBar.visible = false
        if (mode === "folder")
            runOps("mkdir", ["--dest", currentPath, "--name", name])
        else
            runOps("newdoc", ["--template", tpl, "--dest", currentPath, "--name", name])
        keyHandler.forceActiveFocus()
    }

    // --- Trash / delete ----------------------------------------------------
    function requestTrash() {
        var paths = (selectedEntries || []).map(function (e) { return e.path })
        if (paths.length === 0)
            return
        if (ShellSettings.filesConfirmTrash) {
            promptMode = "trash"
            promptTitle = Translation.tr("Move to Trash?")
            promptText = paths.length + " " + Translation.tr("items will be moved to Trash")
            promptPayload = { paths: paths }
            promptField.text = ""
            promptOpen = true
        } else {
            runOps("trash", paths)
        }
    }

    function requestDeletePermanent() {
        var paths = (selectedEntries || []).map(function (e) { return e.path })
        if (paths.length === 0)
            return
        if (ShellSettings.filesConfirmDelete) {
            promptMode = "delete"
            promptTitle = Translation.tr("Delete permanently?")
            promptText = paths.length + " " + Translation.tr("items will be deleted permanently — this cannot be undone")
            promptPayload = { paths: paths }
            promptField.text = ""
            promptOpen = true
        } else {
            runOps("delete", paths)
        }
    }

    function restoreTrashSelection() {
        var paths = (selectedEntries || []).map(function (e) { return e.path })
        if (paths.length === 0)
            return
        runOps("restore", paths)
    }

    function emptyTrash() {
        if (ShellSettings.filesConfirmEmptyTrash) {
            promptMode = "empty-trash"
            promptTitle = Translation.tr("Empty Trash?")
            promptText = Translation.tr("All items in Trash will be deleted permanently")
            promptPayload = {}
            promptField.text = ""
            promptOpen = true
        } else {
            runOps("empty-trash", [])
        }
    }

    // --- Operations engine (FILES-44/45/46, D-275) --------------------------
    function runOps(op, args, label) {
        opsErrors = []
        opsDone = 0
        opsTotal = 0
        opsBytesDone = 0
        opsBytesTotal = 0
        opsCurrent = ""
        opsLabel = label || op
        opsFinished = false
        opsActive = true
        opsProc.command = ["python3", opsScript, op].concat(args || [])
        opsProc.running = true
    }

    function runCopyWithPreflight(op, dest, sources, extra) {
        if (!sources || sources.length === 0)
            return
        pendingOp = {
            op: op, dest: dest, sources: sources.slice(),
            extra: extra || {}
        }
        preflightProc.command = ["python3", opsScript, "preflight", "--dest", dest].concat(sources)
        preflightProc.running = true
    }

    function executePending(policy) {
        var pending = pendingOp || {}
        var op = String(pending.op || "copy")
        var args = ["--dest", String(pending.dest || ""), "--policy", policy || "replace"]
        var sources = pending.sources || []
        for (var i = 0; i < sources.length; i++)
            args.push(sources[i])
        conflictOpen = false
        runOps(op, args, op === "move" ? Translation.tr("Moving") : Translation.tr("Copying"))
        if (pending.extra && pending.extra.clearClipboard)
            clearClipboard()
        pendingOp = {}
    }

    function handleOpsEvent(line) {
        var ev = null
        try {
            ev = JSON.parse(String(line || ""))
        } catch (e) {
            return
        }
        if (!ev || typeof ev !== "object")
            return
        if (ev.event === "progress") {
            opsCurrent = String(ev.current || "")
            opsDone = Number(ev.done || 0)
            opsTotal = Number(ev.total || 0)
            opsBytesDone = Number(ev.bytesDone || 0)
            opsBytesTotal = Number(ev.bytesTotal || 0)
        } else if (ev.event === "error") {
            opsErrors = (opsErrors || []).concat([
                { path: String(ev.path || ""), message: String(ev.message || "") }
            ])
        } else if (ev.event === "done") {
            opsDone = Number(ev.done || opsDone)
            opsTotal = Number(ev.total || opsTotal)
            opsFinished = true
        }
    }

    function finishOps(exitCode) {
        opsActive = false
        opsFinished = true
        if ((opsErrors || []).length > 0) {
            var first = opsErrors[0]
            showNotice(Translation.tr("Operation finished with errors") + ": "
                + String(first.message || first.path || ""), true)
        } else if (exitCode === 0 || opsDone > 0) {
            showNotice(opsLabel + " " + Translation.tr("finished"), false)
        }
        refresh()
        if (propertiesOpen)
            reloadProperties()
        opsFinishTimer.restart()
    }

    function stopOps() {
        if (!opsProc.running)
            return
        opsProc.running = false
        opsActive = false
        opsFinished = true
        showNotice(Translation.tr("Operation stopped"), false)
        opsFinishTimer.restart()
        refresh()
    }

    // --- Properties (FILES-40) ---------------------------------------------
    function openProperties(paths) {
        if (!paths || paths.length === 0)
            return
        propertiesOpen = true
        propertiesData = {}
        propsProc.command = ["python3", propsScript].concat(paths)
        propsProc.running = true
    }

    function reloadProperties() {
        if (!propertiesOpen)
            return
        propsProc.running = true
    }

    // --- Open With (FILES-29, D-268) ---------------------------------------
    function openOpenWith(entry) {
        if (!entry)
            return
        openWithEntry = entry
        openWithMime = String(entry.mime || "application/octet-stream")
        openWithApps = []
        openWithRemember = false
        openWithOpen = true
        openWithProc.command = ["python3", openWithScript, openWithMime]
        openWithProc.running = true
    }

    function fillOpenWith(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || "{}"))
        } catch (e) {
            parsed = null
        }
        var ids = parsed && Array.isArray(parsed.ids) ? parsed.ids : []
        var idSet = {}
        for (var i = 0; i < ids.length; i++) {
            var id = String(ids[i])
            idSet[id] = true
            if (id.endsWith(".desktop"))
                idSet[id.slice(0, -8)] = true
        }
        var all = DesktopEntries.applications.values.slice()
        var matched = all.filter(function (app) {
            return idSet[String(app.id)] === true || idSet[String(app.id) + ".desktop"] === true
        })
        if (matched.length === 0)
            matched = all.filter(function (app) { return !app.noDisplay })
        matched.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        openWithApps = matched
    }

    function parseExecLine(execLine) {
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
        return out
    }

    function launchAppWith(app, path) {
        if (!app)
            return
        var tokens = parseExecLine(app.execString)
        var out = []
        var replaced = false
        for (var i = 0; i < tokens.length; i++) {
            var tok = tokens[i]
            if (tok === "%f" || tok === "%F" || tok === "%u" || tok === "%U") {
                out.push(String(path || ""))
                replaced = true
            } else if (tok === "%i" || tok === "%c" || tok === "%k") {
                continue
            } else {
                out.push(tok)
            }
        }
        if (!replaced && path)
            out.push(String(path))
        var cmd = []
        if (app.runInTerminal)
            cmd = ["foot", "-e"]
        var exec = out.length > 0 ? out : null
        if (exec === null) {
            app.execute()
            return
        }
        Quickshell.execDetached(cmd.concat(exec))
    }

    function chooseOpenWith(app) {
        var entry = openWithEntry
        openWithOpen = false
        if (!entry || !app)
            return
        if (openWithRemember) {
            defaultAppProc.command = ["python3", openWithScript, "--set",
                openWithMime, String(app.id)]
            defaultAppProc.running = true
        }
        launchAppWith(app, entry.path)
    }

    // --- Pickers / prompts -------------------------------------------------
    function openPicker(mode, payload, sources) {
        pickerMode = mode
        pickerPayload = payload || {}
        if (sources)
            pickerPayload.sources = sources
        pickerPath = currentPath && currentPath.charAt(0) === "/" ? currentPath : home
        pickerDirs = []
        pickerOpen = true
        loadPicker()
    }

    function loadPicker() {
        pickerProc.command = ["python3", listScript, pickerPath]
        pickerProc.running = true
    }

    function fillPicker(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || "{}"))
        } catch (e) {
            parsed = null
        }
        var list = parsed && Array.isArray(parsed.entries) ? parsed.entries : []
        pickerDirs = list.filter(function (e) { return e.kind === "dir" })
    }

    function pickerConfirm() {
        var mode = pickerMode
        var payload = pickerPayload || {}
        var dest = pickerPath
        pickerOpen = false
        if (mode === "copy" || mode === "move")
            runCopyWithPreflight(mode, dest, payload.sources || [], {})
        else if (mode === "extract")
            runOps("extract", ["--archive", String(payload.archive || ""), "--dest", dest])
    }

    function openCompressPrompt(fmt) {
        var selected = selectedEntries || []
        if (selected.length === 0)
            return
        var base = selected.length === 1 ? selected[0].name : basename(currentPath)
        var suffix = fmt === "zip" ? ".zip"
            : fmt === "7z" ? ".7z" : "." + fmt
        promptMode = "compress"
        promptTitle = Translation.tr("Compress as ") + fmt
        promptText = Translation.tr("Archive name")
        promptPayload = {
            format: fmt,
            archive: currentPath.replace(/\/+$/, "") + "/" + base + suffix,
            sources: selected.map(function (e) { return e.path })
        }
        promptField.text = base + suffix
        promptOpen = true
        promptField.forceActiveFocus()
        promptField.selectAll()
    }

    function confirmPrompt() {
        var mode = promptMode
        var payload = promptPayload || {}
        promptOpen = false
        if (mode === "trash") {
            runOps("trash", payload.paths || [])
        } else if (mode === "delete") {
            runOps("delete", payload.paths || [])
        } else if (mode === "empty-trash") {
            runOps("empty-trash", [])
        } else if (mode === "compress") {
            var name = String(promptField.text || "").trim()
            if (name === "")
                return
            var archive = currentPath.replace(/\/+$/, "") + "/" + name
            runOps("compress", ["--archive", archive, "--format", String(payload.format || "zip")]
                .concat(payload.sources || []))
        }
        keyHandler.forceActiveFocus()
    }

    // --- Deep search (FILES-50/51) -----------------------------------------
    function startDeepSearch() {
        if (!deepMode)
            return
        if (searchProc.running)
            searchProc.running = false
        searchResults = []
        errorText = ""
        loading = true
        searchRunning = true
        specialMode = "search"
        var args = ["python3", searchScript,
            "--root", searchScope === "everywhere" ? home : currentPath,
            "--query", filterText]
        if (searchKind === "files")
            args.push("--files-only")
        else if (searchKind === "folders")
            args.push("--dirs-only")
        if (searchType !== "")
            args = args.concat(["--type", searchType])
        if (searchScope === "everywhere")
            args.push("--everywhere")
        searchProc.command = args
        searchProc.running = true
    }

    function toggleDeepSearch() {
        deepMode = !deepMode
        if (deepMode) {
            specialMode = "search"
            startDeepSearch()
            searchField.forceActiveFocus()
        } else {
            specialMode = "dir"
            filterText = ""
            loadLocation()
        }
    }

    function handleSearchLine(line) {
        var obj = null
        try {
            obj = JSON.parse(String(line || ""))
        } catch (e) {
            return
        }
        if (!obj)
            return
        if (obj.event === "done") {
            searchRunning = false
            loading = false
            return
        }
        if (obj.path && searchResults.length < 5000) {
            var list = searchResults.slice()
            list.push({
                name: obj.name || basename(obj.path),
                path: obj.path,
                kind: obj.kind || "file",
                mime: "",
                size: obj.size || 0,
                modified: 0,
                permissions: "",
                owner: "",
                group: "",
                hidden: false,
                link: false,
                target: "",
                missing: false
            })
            searchResults = list
        }
    }

    // --- Keyboard (FILES-25) ------------------------------------------------
    function handleKey(event) {
        if (menuShown) {
            if (event.key === Qt.Key_Escape) {
                closeMenu()
                event.accepted = true
            }
            return
        }
        if (dialogOpen) {
            // Nothing behind an open dialog reacts to keys.
            if (event.key === Qt.Key_Escape)
                dismissDialog()
            event.accepted = true
            return
        }
        var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        var shift = (event.modifiers & Qt.ShiftModifier) !== 0
        var list = displayEntries || []
        var cols = viewMode === "grid" ? gridColumns() : 1
        switch (event.key) {
        case Qt.Key_Up:
            moveFocus(-cols)
            event.accepted = true
            return
        case Qt.Key_Down:
            moveFocus(cols)
            event.accepted = true
            return
        case Qt.Key_Left:
            if (viewMode === "grid")
                moveFocus(-1)
            event.accepted = true
            return
        case Qt.Key_Right:
            if (viewMode === "grid")
                moveFocus(1)
            event.accepted = true
            return
        case Qt.Key_Home:
            focusEntryAt(0)
            event.accepted = true
            return
        case Qt.Key_End:
            focusEntryAt(list.length - 1)
            event.accepted = true
            return
        case Qt.Key_PageUp:
            moveFocus(-pageSize())
            event.accepted = true
            return
        case Qt.Key_PageDown:
            moveFocus(pageSize())
            event.accepted = true
            return
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (focusedEntry)
                openEntry(focusedEntry)
            event.accepted = true
            return
        case Qt.Key_Backspace:
            goUp()
            event.accepted = true
            return
        case Qt.Key_F2:
            if (focusedEntry)
                startRename(focusedEntry)
            event.accepted = true
            return
        case Qt.Key_F5:
            refresh()
            event.accepted = true
            return
        case Qt.Key_Delete:
            if (shift)
                requestDeletePermanent()
            else
                requestTrash()
            event.accepted = true
            return
        case Qt.Key_Space:
            if (ctrl && focusedEntry) {
                handleClick(focusedIndex, Qt.ControlModifier)
                event.accepted = true
                return
            }
            break
        case Qt.Key_Escape:
            if (filterText !== "" || deepMode) {
                filterText = ""
                if (deepMode)
                    toggleDeepSearch()
            } else if (specialMode === "search") {
                toggleDeepSearch()
            } else if (selectedCount > 0) {
                clearSelection()
            } else {
                Qt.quit()
            }
            event.accepted = true
            return
        case Qt.Key_Slash:
            if (!ctrl && !shift) {
                beginLocationEdit()
                event.accepted = true
                return
            }
            break
        }
        if (!ctrl && !(event.modifiers & Qt.AltModifier) && event.text
            && event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
            filterText = String(filterText || "") + event.text
            if (deepMode)
                searchDebounce.restart()
            if ((displayEntries || []).length > 0)
                focusEntryAt(0)
            event.accepted = true
            return
        }
        event.accepted = false
    }

    // --- Startup ------------------------------------------------------------
    visible: true
    onClosing: Qt.quit()
    title: "Files"
    minimumWidth: 720
    minimumHeight: 480
    width: defaultWidth
    height: defaultHeight
    color: Theme.c.colFilesWindow

    Component.onCompleted: {
        viewMode = FilesState.lastView !== "" ? FilesState.lastView : ShellSettings.filesDefaultView
        refreshPlaces()
        refreshDevices()
        var start = String(Quickshell.env("FILES_OPEN_PATH") || root.home)
        if (start === "")
            start = root.home
        navigate(start, "dir")
        keyHandler.forceActiveFocus()
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true
        Keys.onPressed: (event) => root.handleKey(event)
    }

    // --- Layout (D-300) ------------------------------------------------------
    // Icon button on the primaryContainer floating toolbar.
    component BarButton: FilesIconButton {
        tooltipPlacement: "top"
        colText: Theme.c.colOnPrimaryContainer
        colBackground: Tokens.withAlpha(Theme.c.colPrimaryContainerHover, 0)
        colBackgroundHover: Theme.c.colPrimaryContainerHover
        colRipple: Theme.c.colPrimaryContainerActive
    }

    // Symbol + label + value line of the details pane.
    component DetailRow: RowLayout {
        property string icon: ""
        property string label: ""
        property string value: ""
        visible: value !== ""
        Layout.fillWidth: true
        spacing: Tokens.filesCardPadding
        MaterialSymbol {
            text: parent.icon
            iconSize: Tokens.iconSize
            color: Theme.c.colOnSurfaceVariant
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            StyledText {
                text: parent.parent.label
                color: Theme.c.colSubtext
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            }
            StyledText {
                Layout.fillWidth: true
                text: parent.parent.value
                color: Theme.c.colOnSurface
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                elide: Text.ElideMiddle
            }
        }
    }

    component NameEditor: Controls.TextField {
        id: editor
        property var entry: null
        implicitHeight: Tokens.filesMenuRowHeight - Tokens.gapSmall
        text: entry ? String(entry.name || "") : ""
        selectByMouse: true
        color: Theme.c.colOnSurface
        selectionColor: Theme.c.colPrimary
        selectedTextColor: Theme.c.colOnPrimary
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
        background: Rectangle {
            color: Theme.c.colSurfaceContainerHighest
            radius: Tokens.radiusVerySmall
            border.width: Tokens.radiusUnsharpen
            border.color: Theme.c.colPrimary
        }
        // Deferred: the loading item may still be hidden at completion, and
        // hidden items cannot take focus.
        Component.onCompleted: Qt.callLater(beginEdit)
        function beginEdit() {
            forceActiveFocus()
            var name = text
            var ext = root.extensionOf(name)
            if (ext.length > 0 && ext.length < name.length)
                select(0, name.length - ext.length)
            else
                selectAll()
        }
        onAccepted: root.commitRename(entry, text)
        Keys.onEscapePressed: root.cancelRename()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.filesPadding
        spacing: Tokens.filesPadding

        // Header (FILES-2, D-296): the whole header is a window drag surface
        // like a normal titlebar — the backdrop MouseArea sits behind the
        // controls, so dragging any blank header area moves the floating
        // Files window while every button, field and breadcrumb still takes
        // its own clicks. Double-click the header to maximise/restore.
        Item {
            id: toolbarWrapper
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.filesHeaderHeight
            Layout.fillHeight: false

            // D-302: see dispatchHeaderDrag(). A native startSystemMove() is
            // not usable: Hyprland's move grab swallows the button release and
            // QtWayland then ignores the next press (D-298). Double-click is
            // detected by press timing (a native double-click is not reliable
            // here).
            MouseArea {
                id: headerDragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.ArrowCursor
                onPressed: (mouse) => {
                    if (mouse.button !== Qt.LeftButton)
                        return
                    var now = Date.now()
                    root.headerDragArmed = false
                    if (now - root.headerLastPress < 400) {
                        root.headerLastPress = 0
                        root.toggleMaximized()
                        return
                    }
                    root.headerLastPress = now
                    var grab = headerDragArea.mapToItem(null, mouse.x, mouse.y)
                    root.headerGrabX = grab.x
                    root.headerGrabY = grab.y
                    root.headerLatestX = grab.x
                    root.headerLatestY = grab.y
                    root.headerSentX = 0
                    root.headerSentY = 0
                    root.headerDragTouch = mouse.source !== Qt.MouseEventNotSynthesized
                    root.headerDragging = false
                    root.headerDragArmed = true
                }
                onPositionChanged: (mouse) => {
                    if (!pressed)
                        return
                    var pos = headerDragArea.mapToItem(null, mouse.x, mouse.y)
                    root.headerPositionChanged(pos.x, pos.y)
                }
                onReleased: (mouse) => root.endHeaderDrag()
                onCanceled: root.endHeaderDrag()
            }

            Timer {
                id: dragMoveTimer
                interval: 16
                repeat: true
                onTriggered: root.flushHeaderDrag(false)
            }

            RowLayout {
                id: toolbarRow
                anchors.fill: parent
                spacing: Tokens.filesPadding

                Item {
                    visible: root.sidebarVisible
                    Layout.preferredWidth: root.compact
                        ? Tokens.filesNavCompactWidth : Tokens.filesNavWidth
                    Layout.fillHeight: true

                    FloatingActionButton {
                        iconText: "add"
                        buttonText: Translation.tr("New")
                        expanded: !root.compact
                        enabled: root.specialMode === "dir"
                        onClicked: root.openMenu("new", Tokens.filesPadding,
                            Tokens.filesHeaderHeight + Tokens.filesPadding * 2)
                    }
                }

                // Back / forward / up share one container.
                Rectangle {
                    implicitWidth: navButtons.implicitWidth
                    implicitHeight: Tokens.touchTarget
                    radius: height / 2
                    color: Theme.c.colSurfaceContainer
                    Row {
                        id: navButtons
                        FilesIconButton {
                            text: "arrow_back"
                            tooltip: Translation.tr("Back")
                            enabled: root.historyIndex > 0
                            onClicked: root.goBack()
                        }
                        FilesIconButton {
                            text: "arrow_forward"
                            tooltip: Translation.tr("Forward")
                            enabled: root.historyIndex < root.history.length - 1
                            onClicked: root.goForward()
                        }
                        FilesIconButton {
                            text: "arrow_upward"
                            tooltip: Translation.tr("Parent folder")
                            enabled: root.specialMode === "dir" && root.currentPath !== "/"
                            onClicked: root.goUp()
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    FilesBreadcrumb {
                        visible: !root.editingLocation
                        anchors.fill: parent
                        path: root.currentPath
                        home: root.home
                        specialTitle: root.specialMode === "dir" ? ""
                            : root.specialMode === "search" ? Translation.tr("Search")
                            : root.locationLabel
                        specialIcon: root.specialSymbol
                        onNavigateTo: (path) => root.navigate(path, "dir")
                        onEditRequested: root.beginLocationEdit()
                    }

                    ToolbarTextField {
                        id: locationField
                        visible: root.editingLocation
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Tokens.touchTarget
                        leftPadding: Tokens.gapLarge
                        colBackground: Theme.c.colSurfaceContainerHigh
                        placeholderText: Translation.tr("Location (Ctrl+L)")
                        onAccepted: root.commitLocation()
                        onActiveFocusChanged: {
                            if (!activeFocus && root.editingLocation)
                                root.editingLocation = false
                        }
                        Keys.onEscapePressed: root.cancelLocation()
                    }
                }

                // Search pill: filters as you type; the trailing toggle
                // searches subfolders (FILES-49/50). Widens while in use.
                Rectangle {
                    id: searchPill
                    readonly property bool inUse: searchField.activeFocus
                        || root.filterText !== "" || root.deepMode
                    Layout.preferredWidth: inUse && !root.compact
                        ? Tokens.filesSearchWidthActive : Tokens.filesSearchWidth
                    Layout.preferredHeight: Tokens.touchTarget
                    radius: height / 2
                    color: inUse ? Theme.c.colSurfaceContainerHigh : Theme.c.colSurfaceContainer

                    Behavior on Layout.preferredWidth {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationFastSpatial)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.gapLarge
                        spacing: 0

                        MaterialSymbol {
                            text: "search"
                            iconSize: Tokens.iconSize
                            color: Theme.c.colOnSurfaceVariant
                        }
                        ToolbarTextField {
                            id: searchField
                            Layout.fillWidth: true
                            colBackground: "transparent"
                            text: root.filterText
                            placeholderText: root.deepMode
                                ? Translation.tr("Search subfolders")
                                : Translation.tr("Filter")
                            onTextEdited: {
                                root.filterText = text
                                if (root.deepMode)
                                    searchDebounce.restart()
                            }
                            Keys.onEscapePressed: {
                                root.filterText = ""
                                if (root.deepMode)
                                    root.toggleDeepSearch()
                                keyHandler.forceActiveFocus()
                            }
                        }
                        FilesIconButton {
                            visible: root.filterText !== ""
                            text: "close"
                            tooltip: Translation.tr("Clear")
                            onClicked: {
                                root.filterText = ""
                                if (root.deepMode)
                                    root.toggleDeepSearch()
                                keyHandler.forceActiveFocus()
                            }
                        }
                        FilesIconButton {
                            text: "manage_search"
                            tooltip: Translation.tr("Search subfolders (Ctrl+Shift+F)")
                            toggled: root.deepMode
                            onClicked: root.toggleDeepSearch()
                        }
                    }
                }

                FilesIconButton {
                    text: "close"
                    tooltip: Translation.tr("Close")
                    onClicked: Qt.quit()
                }
            }
        }

        // Navigation + content card + details pane
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.filesPadding

            FilesSidebar {
                id: sidebar
                visible: root.sidebarVisible
                z: 1 // rail tooltips above the content card
                compact: root.compact
                Layout.preferredWidth: root.compact
                    ? Tokens.filesNavCompactWidth : Tokens.filesNavWidth
                Layout.fillHeight: true
                currentPath: root.currentPath
                specialMode: root.specialMode
                places: root.places
                devices: root.devices
                onNavigate: (path, mode) => {
                    if (mode === "device") {
                        var dev = null
                        for (var i = 0; i < root.devices.length; i++) {
                            if (root.devices[i].path === path)
                                dev = root.devices[i]
                        }
                        if (dev)
                            root.handleDevice(dev)
                        return
                    }
                    root.navigate(path, mode)
                    keyHandler.forceActiveFocus()
                }
                onMenuRequested: (kind, path, x, y) => {
                    if (kind === "bookmark" || kind === "device" || kind === "trash")
                        root.openMenu(kind, x, y, path)
                }
                onSettingsRequested: root.settingsOpen = true
            }

            Rectangle {
                id: contentCard
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.filesCardRadius
                color: Theme.c.colSurfaceContainerLow
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Tokens.filesCardPadding
                    anchors.bottomMargin: 0
                    spacing: Tokens.filesPadding

                    // View bar: what is listed, and how (FILES-9, FILES-18/19)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Tokens.filesViewBarHeight
                        Layout.fillHeight: false
                        spacing: Tokens.gapSmall

                        StyledText {
                            Layout.fillWidth: true
                            Layout.leftMargin: Tokens.gapSmall
                            text: root.summaryText
                            elide: Text.ElideRight
                            color: Theme.c.colOnSurfaceVariant
                        }

                        ConfigButton {
                            visible: root.specialMode === "trash"
                                && (root.entries || []).length > 0
                            text: Translation.tr("Empty Trash")
                            icon: "delete_forever"
                            onClicked: root.emptyTrash()
                        }

                        RippleButton {
                            id: sortButton
                            visible: root.specialMode !== "recent"
                            implicitHeight: Tokens.settingsButtonHeight
                            implicitWidth: sortContent.implicitWidth + Tokens.filesCardPadding * 2
                            padding: 0
                            buttonRadius: height / 2
                            onClicked: {
                                var p = sortButton.mapToItem(null, 0, height + Tokens.gapSmall)
                                root.openMenu("sort", p.x + width - Tokens.filesMenuWidth, p.y)
                            }
                            contentItem: Item {
                                Row {
                                    id: sortContent
                                    anchors.centerIn: parent
                                    spacing: Tokens.gapSmall
                                    MaterialSymbol {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.effectiveSortReverse
                                            ? "arrow_downward" : "arrow_upward"
                                        iconSize: Tokens.fontSizeLarger
                                        color: Theme.c.colOnSurfaceVariant
                                    }
                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.columnLabel(root.effectiveSortKey)
                                        color: Theme.c.colOnSurfaceVariant
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: Tokens.settingsChoiceGap
                            SelectionGroupButton {
                                buttonIcon: "grid_view"
                                leftmost: true
                                toggled: root.viewMode === "grid"
                                onClicked: root.setViewMode("grid")
                                StyledToolTip {
                                    text: Translation.tr("Grid (Ctrl+2)")
                                    shown: parent.hovered
                                    placement: "bottom"
                                    delay: Tokens.durationDefaultSpatial
                                }
                            }
                            SelectionGroupButton {
                                buttonIcon: "view_list"
                                rightmost: true
                                toggled: root.viewMode === "list"
                                onClicked: root.setViewMode("list")
                                StyledToolTip {
                                    text: Translation.tr("List (Ctrl+1)")
                                    shown: parent.hovered
                                    placement: "bottom"
                                    delay: Tokens.durationDefaultSpatial
                                }
                            }
                        }

                        FilesIconButton {
                            visible: root.width >= Tokens.filesDetailsBreakpoint
                            size: Tokens.settingsButtonHeight
                            text: root.previewVisible ? "right_panel_close" : "right_panel_open"
                            tooltip: Translation.tr("Details")
                            toggled: root.previewVisible
                            onClicked: ShellSettings.setFilesSetting(
                                "filesPreviewPane", !ShellSettings.filesPreviewPane)
                        }
                        FilesIconButton {
                            id: moreButton
                            size: Tokens.settingsButtonHeight
                            text: "more_vert"
                            tooltip: Translation.tr("View options")
                            onClicked: {
                                var p = moreButton.mapToItem(null, width, height + Tokens.gapSmall)
                                root.openMenu("view", p.x - Tokens.filesMenuWidth, p.y)
                            }
                        }
                    }

                    // Deep search filters (FILES-51, D-278): three connected groups
                    Flow {
                        Layout.fillWidth: true
                        visible: root.deepMode
                        spacing: Tokens.gapMedium

                        Row {
                            spacing: Tokens.settingsChoiceGap
                            Repeater {
                                model: [
                                    { value: "folder", label: Translation.tr("This folder") },
                                    { value: "everywhere", label: Translation.tr("Everywhere") }
                                ]
                                delegate: SelectionGroupButton {
                                    required property var modelData
                                    required property int index
                                    buttonText: String(modelData.label)
                                    leftmost: index === 0
                                    rightmost: index === 1
                                    toggled: root.searchScope === modelData.value
                                    onClicked: {
                                        root.searchScope = modelData.value
                                        root.startDeepSearch()
                                    }
                                }
                            }
                        }
                        Row {
                            spacing: Tokens.settingsChoiceGap
                            Repeater {
                                model: [
                                    { value: "files", label: Translation.tr("Files") },
                                    { value: "folders", label: Translation.tr("Folders") }
                                ]
                                delegate: SelectionGroupButton {
                                    required property var modelData
                                    required property int index
                                    buttonText: String(modelData.label)
                                    leftmost: index === 0
                                    rightmost: index === 1
                                    toggled: root.searchKind === modelData.value
                                    onClicked: {
                                        root.searchKind = root.searchKind === modelData.value
                                            ? "" : modelData.value
                                        root.startDeepSearch()
                                    }
                                }
                            }
                        }
                        Row {
                            spacing: Tokens.settingsChoiceGap
                            Repeater {
                                id: typeChips
                                model: [
                                    { value: "image", label: Translation.tr("Images") },
                                    { value: "video", label: Translation.tr("Videos") },
                                    { value: "audio", label: Translation.tr("Audio") },
                                    { value: "document", label: Translation.tr("Documents") },
                                    { value: "archive", label: Translation.tr("Archives") },
                                    { value: "code", label: Translation.tr("Code") }
                                ]
                                delegate: SelectionGroupButton {
                                    required property var modelData
                                    required property int index
                                    buttonText: String(modelData.label)
                                    leftmost: index === 0
                                    rightmost: index === typeChips.count - 1
                                    toggled: root.searchType === modelData.value
                                    onClicked: {
                                        root.searchType = root.searchType === modelData.value
                                            ? "" : modelData.value
                                        root.startDeepSearch()
                                    }
                                }
                            }
                        }
                    }

                    // New folder / new document inline name bar (FILES-32/33)
                    Rectangle {
                        id: newNameBar
                        Layout.fillWidth: true
                        visible: false
                        implicitHeight: Tokens.filesHeaderHeight
                        radius: height / 2
                        color: Theme.c.colSurfaceContainerHigh

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.gapLarge
                            anchors.rightMargin: Tokens.gapMedium
                            spacing: Tokens.gapSmall
                            MaterialSymbol {
                                text: root.newNameMode === "document" ? "note_add" : "create_new_folder"
                                fill: 1
                                iconSize: Tokens.iconSizeLarge
                                color: Theme.c.colPrimary
                            }
                            ToolbarTextField {
                                id: newNameField
                                Layout.fillWidth: true
                                colBackground: "transparent"
                                placeholderText: root.newNameMode === "document"
                                    ? Translation.tr("New document name") : Translation.tr("New folder name")
                                onAccepted: root.commitNewName()
                                Keys.onEscapePressed: root.cancelNewName()
                            }
                            DialogButton {
                                buttonText: Translation.tr("Cancel")
                                onClicked: root.cancelNewName()
                            }
                            DialogButton {
                                variant: "filled"
                                buttonText: Translation.tr("Create")
                                onClicked: root.commitNewName()
                            }
                        }
                    }

                    // Grid / list with the empty, loading and error states
                    Item {
                        id: viewArea
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property bool ready: !root.loading && root.errorText === ""
                        onReadyChanged: if (ready) contentIn.restart()

                        // A new folder settles in from below.
                        ParallelAnimation {
                            id: contentIn
                            NumberAnimation {
                                target: viewShift
                                property: "y"
                                from: Tokens.settingsPageSwitchSlide
                                to: 0
                                duration: Theme.motion(Tokens.durationFastSpatial)
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Tokens.curveEmphasizedDecel
                            }
                            NumberAnimation {
                                target: viewArea
                                property: "opacity"
                                from: 0
                                to: 1
                                duration: Theme.motion(Tokens.durationEffects)
                            }
                        }
                        transform: Translate { id: viewShift }

                        // Empty / loading / error states (FILES-8): never blank.
                        MaterialLoadingIndicator {
                            anchors.centerIn: parent
                            visible: root.loading && (root.displayEntries || []).length === 0
                            loading: root.loading
                        }

                        NoticeBox {
                            anchors.centerIn: parent
                            width: Math.min(520, parent.width - 60)
                            visible: !root.loading && root.errorText !== ""
                            icon: "error"
                            text: root.errorText
                            ConfigButton {
                                text: Translation.tr("Retry")
                                icon: "refresh"
                                onClicked: root.refresh()
                            }
                        }

                        PagePlaceholder {
                            readonly property bool filtered: root.filterText !== "" || root.deepMode
                            shown: viewArea.ready && (root.displayEntries || []).length === 0
                            icon: filtered ? "search_off"
                                : root.specialMode === "starred" ? "star"
                                : root.specialMode === "trash" ? "delete"
                                : root.specialMode === "recent" ? "history" : "folder_open"
                            shape: filtered ? MaterialShape.Shape.Cookie9Sided
                                : root.specialMode === "starred" ? MaterialShape.Shape.Sunny
                                : root.specialMode === "dir" ? MaterialShape.Shape.Clover4Leaf
                                : MaterialShape.Shape.Cookie7Sided
                            title: root.deepMode && root.searchRunning ? Translation.tr("Searching…")
                                : root.deepMode && root.filterText === ""
                                    ? Translation.tr("Type to search subfolders")
                                : filtered ? Translation.tr("No matches")
                                : root.specialMode === "starred" ? Translation.tr("No starred items")
                                : root.specialMode === "trash" ? Translation.tr("Trash is empty")
                                : root.specialMode === "recent" ? Translation.tr("No recent files")
                                : Translation.tr("This folder is empty")
                            description: ""
                        }

                        // Grid view (default, D-259). Cells stretch so every
                        // row fills the card; the bottom margin keeps the last
                        // row clear of the floating toolbar.
                        GridView {
                            id: gridView
                            anchors.fill: parent
                            visible: root.viewMode === "grid" && viewArea.ready
                            clip: true
                            cellWidth: Math.floor(width / root.gridColumns())
                            cellHeight: root.gridArtSize + Tokens.filesGridLabelHeight
                                + Tokens.filesGridCellPadding * 2 + Tokens.filesPadding
                                + Tokens.gapSmall
                                + (root.gridCaptions.indexOf("size") >= 0 ? Tokens.filesGridCaptionHeight : 0)
                                + (root.gridCaptions.indexOf("modified") >= 0 ? Tokens.filesGridCaptionHeight : 0)
                            bottomMargin: Tokens.filesToolbarClearance
                            // Only the shown view builds delegates.
                            model: root.viewMode === "grid" ? root.displayEntries : []
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: StyledScrollBar {}

                            delegate: Item {
                                id: gridCell
                                required property var modelData
                                required property int index

                                readonly property bool selected: root.isSelected(modelData.path)
                                readonly property bool focused: root.focusedIndex === index
                                readonly property bool isCut: root.cutPaths.indexOf(modelData.path) >= 0
                                readonly property bool isDirEntry: modelData.kind === "dir"
                                readonly property bool renaming: root.renamingPath === modelData.path

                                width: gridView.cellWidth
                                height: gridView.cellHeight
                                opacity: isCut || modelData.missing ? 0.5 : 1

                                // Selecting morphs the tile to a rounder shape.
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: Tokens.gapTiny
                                    radius: gridCell.selected || dropArea.containsDrag
                                        ? Tokens.radiusLarge : Tokens.radiusSmall
                                    color: dropArea.containsDrag ? Theme.c.colPrimaryContainer
                                        : gridCell.selected ? (cellMouse.containsMouse
                                            ? Theme.c.colSecondaryContainerHover
                                            : Theme.c.colSecondaryContainer)
                                        : cellMouse.pressed ? Theme.c.colLayer1Active
                                        : cellMouse.containsMouse ? Theme.c.colLayer1Hover
                                        : Tokens.withAlpha(Theme.c.colLayer1Hover, 0)
                                    border.width: gridCell.focused && !gridCell.selected
                                        ? Tokens.radiusUnsharpen : 0
                                    border.color: Theme.c.colPrimary

                                    Behavior on radius {
                                        NumberAnimation {
                                            duration: Theme.motion(Tokens.durationFastSpatial)
                                            easing.type: Easing.BezierSpline
                                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                                        }
                                    }
                                    Behavior on color {
                                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                                    }
                                }

                                FilesThumbnail {
                                    id: cellArt
                                    anchors.top: parent.top
                                    anchors.topMargin: Tokens.filesGridCellPadding + Tokens.gapTiny
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: root.gridArtSize
                                    height: root.gridArtSize
                                    sourcePath: gridCell.modelData.path
                                    mime: String(gridCell.modelData.mime || "")
                                    kind: String(gridCell.modelData.kind || "file")
                                    highlighted: gridCell.selected
                                    scale: cellMouse.pressed ? 0.94 : 1

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Theme.motion(Tokens.durationFastSpatial)
                                            easing.type: Easing.BezierSpline
                                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                                        }
                                    }

                                    Rectangle {
                                        visible: FilesState.isStarred(gridCell.modelData.path)
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: -Tokens.gapSmall
                                        width: Tokens.iconSize
                                        height: width
                                        radius: width / 2
                                        color: Theme.c.colPrimary
                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "star"
                                            fill: 1
                                            iconSize: Tokens.fontSizeSmallie
                                            color: Theme.c.colOnPrimary
                                        }
                                    }
                                }

                                Column {
                                    anchors.top: cellArt.bottom
                                    anchors.topMargin: Tokens.filesPadding
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: Tokens.filesPadding
                                    anchors.rightMargin: Tokens.filesPadding
                                    visible: !gridCell.renaming

                                    Text {
                                        width: parent.width
                                        text: String(gridCell.modelData.name || "")
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.Wrap
                                        horizontalAlignment: Text.AlignHCenter
                                        color: gridCell.selected ? Theme.c.colOnSecondaryContainer
                                            : Theme.c.colOnSurface
                                        font.family: Tokens.fontMain
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                        font.weight: Tokens.weightBody
                                        textFormat: Text.PlainText
                                    }
                                    StyledText {
                                        visible: root.gridCaptions.indexOf("size") >= 0
                                            && !gridCell.isDirEntry
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.formatSize(gridCell.modelData.size || 0)
                                        color: Theme.c.colSubtext
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    }
                                    StyledText {
                                        visible: root.gridCaptions.indexOf("modified") >= 0
                                        width: parent.width
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.formatDate(gridCell.modelData.modified)
                                        color: Theme.c.colSubtext
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    }
                                }

                                // Internal drag & drop (FILES-43, D-274): dragging an
                                // item onto a folder moves it; Ctrl copies.
                                Drag.active: cellMouse.drag.active
                                Drag.source: gridCell
                                Drag.hotSpot.x: gridCell.width / 2
                                Drag.hotSpot.y: gridCell.height / 2
                                Drag.mimeData: ({ "text/plain": String(gridCell.modelData.path || "") })
                                Drag.supportedActions: Qt.CopyAction | Qt.MoveAction

                                DropArea {
                                    id: dropArea
                                    anchors.fill: parent
                                    enabled: gridCell.isDirEntry
                                    onDropped: (drop) => root.dropOnFolder(drop, gridCell.modelData.path)
                                }

                                MouseArea {
                                    id: cellMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    drag.target: gridCell.isDirEntry ? null : gridCell
                                    drag.axis: Drag.XAndYAxis
                                    drag.threshold: 12

                                    onClicked: (mouse) => {
                                        keyHandler.forceActiveFocus()
                                        if (mouse.button === Qt.RightButton) {
                                            var p = mapToItem(null, mouse.x, mouse.y)
                                            root.openItemMenu(index, p.x, p.y)
                                        } else {
                                            root.handleClick(index, mouse.modifiers)
                                        }
                                    }
                                    onDoubleClicked: (mouse) => {
                                        if (mouse.button === Qt.LeftButton)
                                            root.handleDoubleClick(index)
                                    }
                                }

                                Loader {
                                    active: gridCell.renaming
                                    anchors.top: cellArt.bottom
                                    anchors.topMargin: Tokens.gapSmall
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: Tokens.gapSmall
                                    sourceComponent: NameEditor { entry: gridCell.modelData }
                                }
                            }
                        }

                        // List view with column header + rows (FILES-18/19/20).
                        // Rows are one segmented group: small gaps, large radii
                        // only at the ends, a rounder shape when selected.
                        Item {
                            id: listArea
                            anchors.fill: parent
                            visible: root.viewMode === "list" && viewArea.ready
                                && (root.displayEntries || []).length > 0

                            RowLayout {
                                id: listHeader
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.leftMargin: Tokens.filesCardPadding
                                anchors.rightMargin: Tokens.filesCardPadding
                                spacing: Tokens.gapMedium
                                height: Tokens.filesListHeaderHeight

                                Repeater {
                                    model: root.listColumns
                                    delegate: Item {
                                        id: headerCell
                                        required property var modelData
                                        required property int index
                                        readonly property bool sorted:
                                            root.effectiveSortKey === String(modelData)
                                        Layout.fillWidth: String(headerCell.modelData) === "name"
                                        Layout.preferredWidth: root.columnWeight(headerCell.modelData) * 80
                                        Layout.fillHeight: true

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Tokens.gapSmall
                                            StyledText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: root.columnLabel(headerCell.modelData)
                                                color: headerCell.sorted || headerMouse.containsMouse
                                                    ? Theme.c.colPrimary : Theme.c.colSubtext
                                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                            }
                                            MaterialSymbol {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: headerCell.sorted
                                                text: root.effectiveSortReverse
                                                    ? "arrow_downward" : "arrow_upward"
                                                iconSize: Tokens.fontSizeNormal
                                                color: Theme.c.colPrimary
                                            }
                                        }
                                        MouseArea {
                                            id: headerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setSort(headerCell.modelData)
                                        }
                                    }
                                }
                            }

                            ListView {
                                id: listView
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: listHeader.bottom
                                anchors.bottom: parent.bottom
                                clip: true
                                spacing: Tokens.gapTiny
                                bottomMargin: Tokens.filesToolbarClearance
                                // Only the shown view builds delegates.
                                model: root.viewMode === "list" ? root.displayEntries : []
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: StyledScrollBar {}

                                delegate: Rectangle {
                                    id: listRow
                                    required property var modelData
                                    required property int index

                                    readonly property bool selected: root.isSelected(modelData.path)
                                    readonly property bool focused: root.focusedIndex === index
                                    readonly property bool isCut: root.cutPaths.indexOf(modelData.path) >= 0
                                    readonly property bool isDirEntry: modelData.kind === "dir"
                                    readonly property real topRadius: selected || index === 0
                                        ? Tokens.radiusNormal : Tokens.radiusUnsharpenMore
                                    readonly property real bottomRadius: selected
                                        || index === listView.count - 1
                                        ? Tokens.radiusNormal : Tokens.radiusUnsharpenMore
                                    readonly property color ink: selected
                                        ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurface

                                    width: listView.width
                                    height: root.listRowHeight
                                    topLeftRadius: topRadius
                                    topRightRadius: topRadius
                                    bottomLeftRadius: bottomRadius
                                    bottomRightRadius: bottomRadius
                                    color: rowDrop.containsDrag ? Theme.c.colPrimaryContainer
                                        : selected ? (rowMouse.containsMouse
                                            ? Theme.c.colSecondaryContainerHover
                                            : Theme.c.colSecondaryContainer)
                                        : rowMouse.pressed ? Theme.c.colSurfaceContainerHighest
                                        : rowMouse.containsMouse ? Theme.c.colSurfaceContainerHigh
                                        : Theme.c.colSurfaceContainer
                                    border.width: focused && !selected ? Tokens.radiusUnsharpen : 0
                                    border.color: Theme.c.colPrimary
                                    opacity: isCut || modelData.missing ? 0.5 : 1

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                                    }

                                    Drag.active: rowMouse.drag.active
                                    Drag.source: listRow
                                    Drag.hotSpot.x: listRow.width / 2
                                    Drag.hotSpot.y: listRow.height / 2
                                    Drag.mimeData: ({ "text/plain": String(listRow.modelData.path || "") })
                                    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction

                                    DropArea {
                                        id: rowDrop
                                        anchors.fill: parent
                                        enabled: listRow.isDirEntry
                                        onDropped: (drop) => root.dropOnFolder(drop, listRow.modelData.path)
                                    }

                                    MouseArea {
                                        id: rowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        drag.target: listRow.isDirEntry ? null : listRow
                                        drag.axis: Drag.XAndYAxis
                                        drag.threshold: 12

                                        onClicked: (mouse) => {
                                            keyHandler.forceActiveFocus()
                                            if (mouse.button === Qt.RightButton) {
                                                var p = mapToItem(null, mouse.x, mouse.y)
                                                root.openItemMenu(index, p.x, p.y)
                                            } else {
                                                root.handleClick(index, mouse.modifiers)
                                            }
                                        }
                                        onDoubleClicked: (mouse) => {
                                            if (mouse.button === Qt.LeftButton)
                                                root.handleDoubleClick(index)
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Tokens.filesCardPadding
                                        anchors.rightMargin: Tokens.filesCardPadding
                                        spacing: Tokens.gapMedium

                                        Repeater {
                                            model: root.listColumns
                                            delegate: Item {
                                                id: listCell
                                                required property var modelData
                                                required property int index
                                                readonly property string column: String(modelData)
                                                readonly property bool renaming: column === "name"
                                                    && root.renamingPath === listRow.modelData.path
                                                Layout.fillWidth: column === "name"
                                                Layout.preferredWidth: root.columnWeight(column) * 80
                                                Layout.fillHeight: true

                                                RowLayout {
                                                    visible: listCell.column === "name"
                                                    anchors.fill: parent
                                                    spacing: Tokens.filesCardPadding

                                                    FilesThumbnail {
                                                        Layout.preferredWidth: root.listArtSize
                                                        Layout.preferredHeight: root.listArtSize
                                                        sourcePath: listCell.column === "name"
                                                            ? listRow.modelData.path : ""
                                                        mime: String(listRow.modelData.mime || "")
                                                        kind: String(listRow.modelData.kind || "file")
                                                        highlighted: listRow.selected
                                                    }
                                                    StyledText {
                                                        visible: !listCell.renaming
                                                        Layout.fillWidth: true
                                                        text: String(listRow.modelData.name || "")
                                                        elide: Text.ElideMiddle
                                                        color: listRow.ink
                                                    }
                                                    Loader {
                                                        visible: active
                                                        active: listCell.renaming
                                                        Layout.fillWidth: true
                                                        sourceComponent: NameEditor { entry: listRow.modelData }
                                                    }
                                                    MaterialSymbol {
                                                        visible: FilesState.isStarred(listRow.modelData.path)
                                                        text: "star"
                                                        fill: 1
                                                        iconSize: Tokens.fontSizeNormal
                                                        color: Theme.c.colPrimary
                                                    }
                                                }

                                                StyledText {
                                                    visible: listCell.column !== "name"
                                                    anchors.fill: parent
                                                    text: root.columnValue(listRow.modelData, listCell.column)
                                                    elide: Text.ElideMiddle
                                                    color: listRow.selected ? listRow.ink
                                                        : Theme.c.colOnSurfaceVariant
                                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Rubber-band selection on blank space (FILES-24)
                        Rectangle {
                            id: rubberRect
                            visible: rubberArea.active
                            color: Tokens.withAlpha(Theme.c.colPrimary, 0.16)
                            radius: Tokens.radiusVerySmall
                            border.width: Tokens.borderWidth
                            border.color: Theme.c.colPrimary
                            x: Math.min(rubberArea.startX, rubberArea.currentX)
                            y: Math.min(rubberArea.startY, rubberArea.currentY)
                            width: Math.abs(rubberArea.currentX - rubberArea.startX)
                            height: Math.abs(rubberArea.currentY - rubberArea.startY)
                            z: 5
                        }

                        MouseArea {
                            id: rubberArea
                            anchors.fill: parent
                            // The column header keeps its own clicks.
                            anchors.topMargin: listArea.visible ? listHeader.height : 0
                            z: 6
                            enabled: viewArea.ready
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            property real startX: 0
                            property real startY: 0
                            property real currentX: 0
                            property real currentY: 0
                            property bool active: false

                            function view() {
                                return root.viewMode === "grid" ? gridView : listView
                            }

                            onPressed: (mouse) => {
                                var v = view()
                                // indexAt() takes content coordinates.
                                if (v.indexAt(mouse.x + v.contentX, mouse.y + v.contentY) >= 0) {
                                    mouse.accepted = false
                                    return
                                }
                                root.clearSelection()
                                keyHandler.forceActiveFocus()
                                if (mouse.button === Qt.RightButton) {
                                    var p = mapToItem(null, mouse.x, mouse.y)
                                    root.openMenu("background", p.x, p.y)
                                    return
                                }
                                startX = mouse.x
                                startY = mouse.y + y
                                currentX = startX
                                currentY = startY
                            }
                            onPositionChanged: (mouse) => {
                                if (!(pressedButtons & Qt.LeftButton))
                                    return
                                currentX = Math.max(0, Math.min(width, mouse.x))
                                currentY = Math.max(y, Math.min(y + height, mouse.y + y))
                                if (Math.abs(currentX - startX) + Math.abs(currentY - startY) > 6)
                                    active = true
                                if (!active)
                                    return
                                var v = view()
                                root.selectInRect(
                                    Math.min(startX, currentX) + v.contentX,
                                    Math.min(startY, currentY) - y + v.contentY,
                                    Math.max(startX, currentX) + v.contentX,
                                    Math.max(startY, currentY) - y + v.contentY)
                            }
                            onReleased: active = false
                            onCanceled: active = false
                        }
                    }
                }

                // Floating toolbar: the actions for the current selection, or
                // Paste while something is on the clipboard (FILES-9, D-300).
                Toolbar {
                    id: selectionBar
                    readonly property bool pasteMode: root.selectedCount === 0
                    readonly property bool raised: !rubberArea.active
                        && (root.selectedCount > 0
                            || (root.clipboardHasData && root.specialMode === "dir"))
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: raised ? Tokens.filesCardPadding : -height - Tokens.gapLarge
                    visible: anchors.bottomMargin > -height
                    z: 10
                    spacing: 0
                    colBackground: Theme.c.colPrimaryContainer

                    Behavior on anchors.bottomMargin {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationDefaultSpatial)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                        }
                    }

                    BarButton {
                        text: "close"
                        tooltip: selectionBar.pasteMode ? Translation.tr("Clear clipboard")
                            : Translation.tr("Clear selection (Esc)")
                        onClicked: selectionBar.pasteMode ? root.clearClipboard()
                            : root.clearSelection()
                    }
                    StyledText {
                        Layout.leftMargin: Tokens.gapSmall
                        Layout.rightMargin: Tokens.gapLarge
                        text: selectionBar.pasteMode
                            ? root.countLabel((root.clipboardPaths || []).length)
                                + (root.clipboardMode === "cut" ? " " + Translation.tr("to move")
                                   : " " + Translation.tr("copied"))
                            : root.selectedCount + " " + Translation.tr("selected")
                                + (root.selectedSize > 0
                                   ? " · " + root.formatSize(root.selectedSize) : "")
                        color: Theme.c.colOnPrimaryContainer
                    }

                    // Paste
                    DialogButton {
                        variant: "filled"
                        visible: selectionBar.pasteMode
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignVCenter
                        buttonText: root.clipboardMode === "cut"
                            ? Translation.tr("Move here") : Translation.tr("Paste here")
                        onClicked: root.pasteInto(root.currentPath)
                    }

                    // Selection
                    BarButton {
                        visible: !selectionBar.pasteMode && root.specialMode !== "trash"
                        text: "content_copy"
                        tooltip: Translation.tr("Copy (Ctrl+C)")
                        onClicked: root.triggerMenu("copy")
                    }
                    BarButton {
                        visible: !selectionBar.pasteMode && root.specialMode !== "trash"
                        text: "content_cut"
                        tooltip: Translation.tr("Cut (Ctrl+X)")
                        onClicked: root.triggerMenu("cut")
                    }
                    BarButton {
                        visible: root.selectedCount === 1 && root.specialMode === "dir"
                        text: "edit"
                        tooltip: Translation.tr("Rename (F2)")
                        onClicked: root.triggerMenu("rename")
                    }
                    BarButton {
                        visible: root.selectedCount === 1 && root.specialMode !== "trash"
                        readonly property bool starred: root.selectedCount === 1
                            && FilesState.isStarred(root.selectedEntries[0].path)
                        text: "star"
                        contentItem: MaterialSymbol {
                            text: "star"
                            fill: parent.starred ? 1 : 0
                            iconSize: Tokens.controlToggleExpandedIconSize
                            color: Theme.c.colOnPrimaryContainer
                        }
                        tooltip: starred ? Translation.tr("Unstar") : Translation.tr("Star")
                        onClicked: root.triggerMenu("star")
                    }
                    BarButton {
                        visible: !selectionBar.pasteMode && root.specialMode === "trash"
                        text: "restore_from_trash"
                        tooltip: Translation.tr("Restore")
                        onClicked: root.triggerMenu("restore")
                    }
                    BarButton {
                        visible: !selectionBar.pasteMode
                        text: root.specialMode === "trash" ? "delete_forever" : "delete"
                        tooltip: root.specialMode === "trash"
                            ? Translation.tr("Delete permanently")
                            : Translation.tr("Move to Trash (Del)")
                        onClicked: root.triggerMenu(
                            root.specialMode === "trash" ? "delete-perm" : "trash")
                    }
                    BarButton {
                        id: barMore
                        visible: !selectionBar.pasteMode
                        text: "more_vert"
                        tooltip: Translation.tr("More actions")
                        onClicked: {
                            var p = barMore.mapToItem(null, 0, 0)
                            root.openMenu("item", p.x, p.y, root.selectedEntries[0].path)
                        }
                    }
                }
            }

            // Details pane (FILES-53, D-280): the selected item, otherwise the
            // current folder — it never appears or disappears on a click, so the
            // grid does not reflow under the pointer.
            Rectangle {
                id: previewPane
                readonly property var entry: root.detailsEntry
                readonly property bool isFolder: !!entry && (entry.kind === "dir" || entry.kind === "view")
                readonly property bool isImage: !!entry
                    && /^image\/(png|jpeg|webp|gif|svg\+xml|bmp|tiff)/.test(String(entry.mime || ""))
                visible: root.previewVisible
                Layout.preferredWidth: Tokens.filesDetailsWidth
                Layout.fillHeight: true
                radius: Tokens.filesCardRadius
                color: Theme.c.colSurfaceContainerLow
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Tokens.gapLarge
                    spacing: Tokens.gapLarge

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Tokens.filesDetailsHeroHeight
                        FilesThumbnail {
                            anchors.centerIn: parent
                            width: hasThumb ? parent.width : Tokens.filesGridArt[3]
                            height: hasThumb ? parent.height : width
                            crop: false
                            viewSymbol: root.specialSymbol
                            sourcePath: previewPane.entry ? String(previewPane.entry.path || "") : ""
                            mime: previewPane.entry ? String(previewPane.entry.mime || "") : ""
                            kind: previewPane.entry ? String(previewPane.entry.kind || "file") : "file"
                        }
                        // Only read for the natural size of an image.
                        Image {
                            id: previewImage
                            visible: false
                            source: root.previewVisible && previewPane.isImage
                                ? "file://" + String(previewPane.entry.path || "")
                                    .split("/").map(encodeURIComponent).join("/") : ""
                            asynchronous: true
                            cache: false
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: previewPane.entry ? String(previewPane.entry.name || "") : ""
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: Theme.c.colOnSurface
                        font.family: Tokens.fontTitle
                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                        font.variableAxes: ({ "wght": Tokens.weightTitle })
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.filesCardPadding

                        DetailRow {
                            icon: "category"
                            label: Translation.tr("Type")
                            value: root.typeLabel(previewPane.entry)
                        }
                        DetailRow {
                            icon: "database"
                            label: Translation.tr("Size")
                            value: previewPane.entry && !previewPane.isFolder
                                ? root.formatSize(previewPane.entry.size || 0) : ""
                        }
                        DetailRow {
                            icon: "aspect_ratio"
                            label: Translation.tr("Dimensions")
                            value: previewImage.status === Image.Ready
                                ? previewImage.implicitWidth + " × " + previewImage.implicitHeight : ""
                        }
                        DetailRow {
                            icon: "inventory_2"
                            label: Translation.tr("Contents")
                            value: previewPane.entry && previewPane.entry.current
                                ? root.summaryText : ""
                        }
                        DetailRow {
                            icon: "schedule"
                            label: Translation.tr("Modified")
                            value: previewPane.entry && previewPane.entry.modified
                                ? root.formatDate(previewPane.entry.modified) : ""
                        }
                        DetailRow {
                            icon: "folder"
                            label: Translation.tr("Location")
                            value: previewPane.entry && previewPane.entry.path
                                ? root.dirname(String(previewPane.entry.path)) : ""
                        }
                    }

                    // Text/code preview, capped (FILES-53)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: previewFile.visibleText && previewText !== ""
                        radius: Tokens.radiusSmall
                        color: Theme.c.colSurfaceContainer
                        clip: true

                        Flickable {
                            id: textFlick
                            anchors.fill: parent
                            anchors.margins: Tokens.gapMedium
                            contentHeight: previewBody.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            ScrollBar.vertical: StyledScrollBar {}
                            StyledText {
                                id: previewBody
                                width: textFlick.width
                                text: previewText
                                wrapMode: Text.WrapAnywhere
                                color: Theme.c.colOnSurfaceVariant
                                font.family: Tokens.fontMono
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                            }
                        }
                    }
                    Item {
                        Layout.fillHeight: true
                        visible: !(previewFile.visibleText && previewText !== "")
                    }
                }
            }
        }
    }

    // --- Inline progress card (FILES-44, D-275) ------------------------------
    Rectangle {
        id: progressCard
        visible: root.opsActive || root.opsFinished
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.filesPadding + Tokens.filesCardPadding
        width: Tokens.filesProgressWidth
        radius: Tokens.radiusLarge
        color: Theme.c.colSurfaceContainerHigh
        z: 1800
        implicitHeight: progressColumn.implicitHeight + Tokens.filesCardPadding * 2

        StyledRectangularShadow { target: progressCard; z: -1 }

        ColumnLayout {
            id: progressColumn
            anchors.fill: parent
            anchors.margins: Tokens.filesCardPadding
            anchors.leftMargin: Tokens.gapLarge
            spacing: Tokens.gapSmall

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium
                MaterialSymbol {
                    text: root.opsActive ? "sync" : (root.opsErrors.length > 0 ? "error" : "check_circle")
                    fill: 1
                    iconSize: Tokens.iconSizeLarge
                    color: root.opsErrors.length > 0 ? Theme.c.colError : Theme.c.colPrimary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        Layout.fillWidth: true
                        text: root.opsLabel
                        color: Theme.c.colOnSurface
                        elide: Text.ElideRight
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: root.opsCurrent !== ""
                        text: root.opsCurrent
                        color: Theme.c.colSubtext
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        elide: Text.ElideMiddle
                    }
                }
                FilesIconButton {
                    text: root.opsActive ? "stop" : "close"
                    tooltip: root.opsActive ? Translation.tr("Stop") : Translation.tr("Dismiss")
                    tooltipPlacement: "top"
                    onClicked: {
                        if (root.opsActive) {
                            root.stopOps()
                        } else {
                            root.opsFinished = false
                            root.opsErrors = []
                        }
                    }
                }
            }

            StyledProgressBar {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.gapSmall
                Layout.bottomMargin: Tokens.gapSmall
                wavy: root.opsActive
                value: root.opsBytesTotal > 0 ? Math.min(1, root.opsBytesDone / root.opsBytesTotal)
                    : root.opsTotal > 0 ? Math.min(1, root.opsDone / root.opsTotal)
                    : root.opsFinished ? 1 : 0
            }

            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    text: root.opsDone + " / " + root.opsTotal
                    color: Theme.c.colSubtext
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                }
                Item { Layout.fillWidth: true }
                StyledText {
                    visible: root.opsBytesTotal > 0
                    text: root.formatSize(root.opsBytesDone) + " / " + root.formatSize(root.opsBytesTotal)
                    color: Theme.c.colSubtext
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: (root.opsErrors || []).length > 0
                text: root.opsErrors.length > 0
                    ? Translation.tr("Failed") + ": " + root.opsErrors.map(function (e) {
                        return String(e.message || e.path || "")
                    }).slice(0, 3).join("; ") : ""
                color: Theme.c.colError
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                wrapMode: Text.Wrap
            }
        }
    }

    // --- Notice (FILES-46) ---------------------------------------------------
    NoticeBox {
        id: notice
        visible: root.noticeVisible
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.filesPadding + Tokens.filesToolbarClearance
        width: Math.min(560, parent.width - 80)
        icon: root.noticeError ? "error" : "info"
        text: root.noticeText
        z: 1900
        ConfigButton {
            text: Translation.tr("Dismiss")
            icon: "close"
            flat: true
            onClicked: root.noticeVisible = false
        }
    }

    // --- Context menu --------------------------------------------------------
    MouseArea {
        visible: root.menuShown
        anchors.fill: parent
        z: 1999
        acceptedButtons: Qt.AllButtons
        onPressed: root.closeMenu()
    }
    FilesContextMenu {
        id: contextMenu
        shown: root.menuShown
        anchorX: root.menuX
        anchorY: root.menuY
        items: root.menuShown ? root.buildMenuItems() : []
        onTriggered: (id) => root.triggerMenu(id)
        onDismissed: root.closeMenu()
    }

    // --- Settings dialog (FILES-56) -----------------------------------------
    FilesSettingsDialog {
        show: root.settingsOpen
        onDefaultViewSelected: (view) => root.setViewMode(view)
        onDismiss: {
            root.settingsOpen = false
            keyHandler.forceActiveFocus()
        }
    }

    // --- Properties dialog (FILES-40) ---------------------------------------
    FilesPropertiesDialog {
        show: root.propertiesOpen
        propsData: root.propertiesData
        onDismiss: {
            root.propertiesOpen = false
            keyHandler.forceActiveFocus()
        }
        onChmodRequested: (path, mode) => {
            root.runOps("chmod", ["--src", path, "--mode", mode])
        }
    }

    // --- Conflict dialog (FILES-45, D-275) ----------------------------------
    WindowDialog {
        anchors.fill: parent
        show: root.conflictOpen
        icon: "file_copy"
        title: Translation.tr("A file with the same name already exists")
        dialogWidth: 480
        onDismiss: root.dismissDialog()

        StyledText {
            Layout.fillWidth: true
            text: String((root.pendingOp.sources || [])[0] || "")
            color: Theme.c.colOnSurfaceVariant
            elide: Text.ElideMiddle
        }
        ConfigSwitch {
            icon: "done_all"
            text: Translation.tr("Apply to all")
            checked: root.applyAllConflicts
            onToggled: (value) => root.applyAllConflicts = value
        }

        actions: [
            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: root.dismissDialog()
            },
            DialogButton {
                buttonText: Translation.tr("Skip")
                onClicked: root.executePending("skip")
            },
            DialogButton {
                buttonText: Translation.tr("Keep both")
                onClicked: root.executePending("rename")
            },
            DialogButton {
                variant: "filled"
                danger: true
                buttonText: Translation.tr("Replace")
                onClicked: root.executePending("replace")
            }
        ]
    }

    // --- Prompt dialog (confirmations, archive name) ------------------------
    WindowDialog {
        anchors.fill: parent
        show: root.promptOpen
        readonly property bool compress: root.promptMode === "compress"
        readonly property bool destroys: root.promptMode === "delete"
            || root.promptMode === "empty-trash"
        centered: !compress
        danger: destroys
        icon: compress ? "folder_zip" : destroys ? "delete_forever" : "delete"
        title: root.promptTitle
        text: root.promptText
        initialFocus: compress ? promptField : null
        onDismiss: root.dismissDialog()

        ToolbarTextField {
            id: promptField
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Tokens.touchTarget
            leftPadding: Tokens.gapLarge
            colBackground: Theme.c.colSurfaceContainerHighest
            visible: root.promptMode === "compress"
            onAccepted: root.confirmPrompt()
            Keys.onEscapePressed: root.dismissDialog()
        }

        actions: [
            DialogButton {
                variant: root.promptMode === "compress" ? "text" : "tonal"
                buttonText: Translation.tr("Cancel")
                onClicked: root.dismissDialog()
            },
            DialogButton {
                variant: "filled"
                danger: root.promptMode === "delete" || root.promptMode === "empty-trash"
                buttonText: root.promptMode === "trash" ? Translation.tr("Move to Trash")
                    : root.promptMode === "delete" ? Translation.tr("Delete")
                    : root.promptMode === "empty-trash" ? Translation.tr("Empty Trash")
                    : Translation.tr("Compress")
                onClicked: root.confirmPrompt()
            }
        ]
    }

    // --- Folder picker dialog (Copy To / Move To / Extract To; FILES-36) ----
    WindowDialog {
        anchors.fill: parent
        show: root.pickerOpen
        icon: root.pickerMode === "copy" ? "folder_copy" : "drive_file_move"
        title: root.pickerMode === "copy" ? Translation.tr("Copy to")
            : root.pickerMode === "move" ? Translation.tr("Move to")
            : Translation.tr("Extract to")
        dialogWidth: 540
        dialogHeight: 540
        onDismiss: root.dismissDialog()

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: Tokens.gapSmall
            FilesIconButton {
                text: "arrow_upward"
                tooltip: Translation.tr("Parent folder")
                onClicked: {
                    root.pickerPath = root.parentOf(root.pickerPath)
                    root.loadPicker()
                }
            }
            ToolbarTextField {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: Tokens.touchTarget
                leftPadding: Tokens.gapLarge
                colBackground: Theme.c.colSurfaceContainerHighest
                text: root.pickerPath
                onAccepted: {
                    root.pickerPath = root.normalizePath(text)
                    root.loadPicker()
                }
                Keys.onEscapePressed: root.dismissDialog()
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.pickerDirs
            spacing: Tokens.gapTiny
            ScrollBar.vertical: StyledScrollBar {}
            delegate: ListRow {
                required property var modelData
                width: ListView.view ? ListView.view.width : 0
                icon: "folder"
                title: String(modelData.name || "")
                onClicked: {
                    root.pickerPath = String(modelData.path || "")
                    root.loadPicker()
                }
            }
        }

        actions: [
            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: root.dismissDialog()
            },
            DialogButton {
                variant: "filled"
                buttonText: root.pickerMode === "copy" ? Translation.tr("Copy here")
                    : root.pickerMode === "move" ? Translation.tr("Move here")
                    : Translation.tr("Extract here")
                onClicked: root.pickerConfirm()
            }
        ]
    }

    // --- Open With chooser (FILES-29, D-268) --------------------------------
    WindowDialog {
        anchors.fill: parent
        show: root.openWithOpen
        icon: "apps"
        title: Translation.tr("Open with")
        dialogWidth: 520
        dialogHeight: 580
        onDismiss: root.dismissDialog()

        StyledText {
            Layout.fillWidth: true
            text: root.openWithEntry ? String(root.openWithEntry.name || "")
                + " · " + root.openWithMime : ""
            color: Theme.c.colOnSurfaceVariant
            elide: Text.ElideMiddle
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.openWithApps
            spacing: Tokens.gapTiny
            ScrollBar.vertical: StyledScrollBar {}
            delegate: ListRow {
                required property var modelData
                width: ListView.view ? ListView.view.width : 0
                icon: "apps"
                title: String(modelData.name || modelData.id || "")
                subtitle: String(modelData.comment || "")
                onClicked: root.chooseOpenWith(modelData)
            }
        }
        ConfigSwitch {
            icon: "bookmark_added"
            text: Translation.tr("Remember for this file type")
            checked: root.openWithRemember
            onToggled: (value) => root.openWithRemember = value
        }

        actions: [
            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: root.dismissDialog()
            }
        ]
    }

    // --- Select by glob dialog (FILES-24) -----------------------------------
    WindowDialog {
        anchors.fill: parent
        show: root.selectGlobOpen
        icon: "select_all"
        title: Translation.tr("Select by pattern")
        initialFocus: globField
        dialogWidth: 400
        onDismiss: root.dismissDialog()

        ToolbarTextField {
            id: globField
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Tokens.touchTarget
            leftPadding: Tokens.gapLarge
            colBackground: Theme.c.colSurfaceContainerHighest
            text: "*"
            placeholderText: "*.png"
            onAccepted: {
                root.selectByGlob(text)
                root.dismissDialog()
            }
            Keys.onEscapePressed: root.dismissDialog()
        }

        actions: [
            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: root.dismissDialog()
            },
            DialogButton {
                variant: "filled"
                buttonText: Translation.tr("Select")
                onClicked: {
                    root.selectByGlob(globField.text)
                    root.dismissDialog()
                }
            }
        ]
    }

    // --- Drag & drop handler (FILES-43, D-274) ------------------------------
    function dropOnFolder(drop, targetPath) {
        var raw = String(drop.getDataAsString("text/plain") || "").trim()
        if (raw === "" || !targetPath)
            return
        var paths = raw.split("\n").filter(function (p) { return p !== "" })
        if (paths.length === 0)
            return
        drop.acceptProposedAction()
        var copy = drop.action === Qt.CopyAction
        runCopyWithPreflight(copy ? "copy" : "move", String(targetPath), paths, {})
    }

    // --- Shortcuts (FILES-25, D-251) ----------------------------------------
    Item {
        id: shortcutHost
        anchors.fill: parent

        Shortcut { sequence: "F5"; onActivated: root.refresh() }
        Shortcut { sequence: "Ctrl+R"; onActivated: root.refresh() }
        Shortcut { sequence: "Ctrl+H"; onActivated: root.toggleHidden() }
        Shortcut { sequence: "Ctrl+L"; onActivated: root.beginLocationEdit() }
        Shortcut {
            sequence: "Ctrl+F"
            onActivated: {
                if (root.deepMode) root.toggleDeepSearch()
                searchField.forceActiveFocus()
                searchField.selectAll()
            }
        }
        Shortcut {
            sequence: "Ctrl+Shift+F"
            onActivated: {
                if (!root.deepMode) root.toggleDeepSearch()
                else {
                    root.startDeepSearch()
                    searchField.forceActiveFocus()
                }
            }
        }
        Shortcut { sequence: "Ctrl+1"; onActivated: root.setViewMode("list") }
        Shortcut { sequence: "Ctrl+2"; onActivated: root.setViewMode("grid") }
        Shortcut { sequence: "Ctrl+="; onActivated: root.zoomBy(1) }
        Shortcut { sequence: "Ctrl+Plus"; onActivated: root.zoomBy(1) }
        Shortcut { sequence: "Ctrl+-"; onActivated: root.zoomBy(-1) }
        Shortcut { sequence: "Ctrl+0"; onActivated: root.zoomReset() }
        Shortcut {
            sequence: "Ctrl+A"
            onActivated: if (!searchField.activeFocus && !locationField.activeFocus) root.selectAll()
        }
        Shortcut { sequence: "Ctrl+Shift+I"; onActivated: root.invertSelection() }
        Shortcut {
            sequence: "Ctrl+S"
            onActivated: {
                globField.text = "*"
                root.selectGlobOpen = true
                globField.forceActiveFocus()
            }
        }
        Shortcut {
            sequence: "Ctrl+C"
            onActivated: if (!searchField.activeFocus && !locationField.activeFocus) {
                root.setClipboard("copy", (root.selectedEntries || []).map(function (e) { return e.path }))
            }
        }
        Shortcut {
            sequence: "Ctrl+X"
            onActivated: if (!searchField.activeFocus && !locationField.activeFocus) {
                root.setClipboard("cut", (root.selectedEntries || []).map(function (e) { return e.path }))
            }
        }
        Shortcut {
            sequence: "Ctrl+V"
            onActivated: if (!searchField.activeFocus && !locationField.activeFocus) root.pasteInto(root.currentPath)
        }
        Shortcut {
            sequence: "Ctrl+D"
            onActivated: {
                if (root.specialMode === "dir")
                    FilesState.addBookmark(root.currentPath)
            }
        }
        Shortcut { sequence: "Ctrl+Shift+N"; onActivated: root.showNewName("folder", "") }
        Shortcut {
            sequence: "Ctrl+Shift+M"
            onActivated: {
                var e = (root.selectedEntries || [])[0]
                if (e)
                    root.runOps("link", ["--src", e.path, "--dest", root.currentPath])
            }
        }
        Shortcut { sequence: "Alt+Left"; onActivated: root.goBack() }
        Shortcut { sequence: "Alt+Right"; onActivated: root.goForward() }
        Shortcut { sequence: "Alt+Up"; onActivated: root.goUp() }
        Shortcut { sequence: "Alt+Home"; onActivated: root.goHome() }
        Shortcut { sequence: "Ctrl+B"; onActivated: root.sidebarVisible = !root.sidebarVisible }
        Shortcut {
            sequence: "Shift+F10"
            onActivated: {
                if (root.selectedCount > 0 || root.focusedEntry)
                    root.openMenu("item", root.width / 2 - 130, root.height / 2 - 200,
                        root.focusedEntry ? root.focusedEntry.path : "")
                else
                    root.openMenu("background", root.width / 2 - 130, root.height / 2 - 200)
            }
        }
    }

    // --- Processes -----------------------------------------------------------
    Process {
        id: listProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.applyListing(this.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (root.loading)
                root.loading = false
            root.quietRefresh = false
        }
    }

    Process {
        id: placesProc
        command: ["python3", listScript, "--places"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    var next = Array.isArray(parsed.entries) ? parsed.entries : []
                    if (JSON.stringify(next) !== JSON.stringify(root.places || []))
                        root.places = next
                } catch (e) {
                    if ((root.places || []).length > 0)
                        root.places = []
                }
            }
        }
    }

    Process {
        id: devicesProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    var list = Array.isArray(parsed.entries) ? parsed.entries : []
                    if (JSON.stringify(list) !== JSON.stringify(root.devices || []))
                        root.devices = list
                    if (root.specialMode === "devices"
                        && JSON.stringify(list) !== JSON.stringify(root.entries || []))
                        root.entries = list
                } catch (e) {
                    if ((root.devices || []).length > 0)
                        root.devices = []
                }
            }
        }
    }

    Process {
        id: mountProc
        property var target: null
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var out = String(this.text || "").trim()
                var m = out.match(/Mounted\s+\S+\s+at\s+(.+)$/m)
                if (m && m[1]) {
                    root.navigate(m[1].trim(), "dir")
                    return
                }
                if (mountProc.target && mountProc.target.kind === "mtp") {
                    var lines = out.split("\n").map(function (l) { return l.trim() })
                        .filter(function (l) { return l !== "" })
                    if (lines.length > 0 && lines[lines.length - 1].charAt(0) === "/") {
                        root.navigate(lines[lines.length - 1], "dir")
                        return
                    }
                    if (out !== "" && out.indexOf("Mounted") < 0 && out !== "")
                        root.showNotice(out, true)
                    return
                }
                if (out !== "" && out.indexOf("Mounted") < 0 && out.indexOf("unmounted") < 0
                    && out.indexOf("powered off") < 0)
                    root.showNotice(out, true)
                root.refresh()
                root.refreshDevices()
            }
        }
    }

    Process {
        id: searchProc
        stdout: SplitParser {
            onRead: (line) => root.handleSearchLine(line)
        }
        onExited: (exitCode, exitStatus) => {
            root.searchRunning = false
            root.loading = false
        }
    }

    Process {
        id: opsProc
        stdout: SplitParser {
            onRead: (line) => root.handleOpsEvent(line)
        }
        onExited: (exitCode, exitStatus) => root.finishOps(exitCode)
    }

    Process {
        id: preflightProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var conflicts = []
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    conflicts = Array.isArray(parsed.conflicts) ? parsed.conflicts : []
                } catch (e) {
                    conflicts = []
                }
                if (conflicts.length > 0)
                    root.conflictOpen = true
                else
                    root.executePending("replace")
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.conflictOpen = false
        }
    }

    Process {
        id: propsProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    root.propertiesData = JSON.parse(String(this.text || "{}"))
                } catch (e) {
                    root.propertiesData = { items: [] }
                }
            }
        }
    }

    Process {
        id: openWithProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.fillOpenWith(this.text)
        }
    }

    Process {
        id: defaultAppProc
    }

    Process {
        id: pickerProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.fillPicker(this.text)
        }
    }

    Process {
        id: templatesProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    root.templates = (Array.isArray(parsed.entries) ? parsed.entries : [])
                        .filter(function (e) { return e.kind === "file" })
                } catch (e) {
                    root.templates = []
                }
            }
        }
    }

    Process {
        id: scriptsProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    root.scripts = Array.isArray(parsed.entries) ? parsed.entries : []
                } catch (e) {
                    root.scripts = []
                }
            }
        }
    }

    Process {
        id: copyTextProc
        property string pending: ""
        stdinEnabled: true
        command: ["wl-copy"]
        onStarted: {
            if (pending !== "")
                write(pending)
            pending = ""
            stdinEnabled = false
        }
    }

    Process {
        id: wlCopyProc
        property string pending: ""
        stdinEnabled: true
        command: ["wl-copy", "--type", "x-special/gnome-copied-files"]
        onStarted: {
            if (pending !== "")
                write(pending)
            pending = ""
            stdinEnabled = false
        }
    }

    Process {
        id: externalClipboardProc
        command: ["bash", "-c",
            "wl-paste --type x-special/gnome-copied-files 2>/dev/null || wl-paste --type text/uri-list 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                    .map(function (l) { return l.trim() })
                    .filter(function (l) { return l !== "" })
                var mode = "copy"
                var start = 0
                if (lines.length > 0 && (lines[0] === "copy" || lines[0] === "cut")) {
                    mode = lines[0]
                    start = 1
                }
                var paths = []
                for (var i = start; i < lines.length; i++) {
                    if (lines[i].charAt(0) === "#")
                        continue
                    var p = root.pathFromUri(lines[i])
                    if (p !== "")
                        paths.push(p)
                }
                if (paths.length > 0) {
                    root.clipboardMode = mode
                    root.clipboardPaths = paths
                    var dest = root.pendingPasteDest
                    root.pendingPasteDest = ""
                    if (dest !== "")
                        root.pasteInto(dest)
                } else {
                    root.pendingPasteDest = ""
                    root.showNotice(Translation.tr("Clipboard has no files"), false)
                }
            }
        }
    }

    FileView {
        id: previewFile
        path: ""
        preload: true
        printErrors: false
        property bool visibleText: false
        onLoaded: {
            var text = String(previewFile.text() || "")
            root.previewText = text.slice(0, 12000)
            visibleText = root.previewText !== ""
        }
        onLoadFailed: {
            root.previewText = ""
            visibleText = false
        }
    }

    property string previewText: ""

    FileView {
        id: openRequestFile
        path: root.requestFile
        preload: true
        printErrors: false
        onLoaded: root.handleOpenRequest(openRequestFile.text())
        onFileChanged: reload()
        watchChanges: true
    }

    function handleOpenRequest(text) {
        var req = String(text || "").trim()
        if (req === "" || req === lastOpenRequest)
            return
        lastOpenRequest = req
        navigate(req, "dir")
    }

    // Keep the preview metadata/text up to date with the selection.
    onPreviewEntryChanged: {
        var entry = previewEntry
        previewText = ""
        previewFile.visibleText = false
        previewFile.path = ""
        if (!entry || entry.kind === "dir")
            return
        var mime = String(entry.mime || "")
        var isText = mime.indexOf("text/") === 0
            || /json|xml|javascript|x-shellscript|x-python|x-yaml/.test(mime)
            || /\.(txt|md|qml|js|ts|py|sh|json|yaml|yml|toml|css|html?|c|cpp|h|rs|go|lua|log|conf|cfg|ini)$/i.test(String(entry.name || ""))
        if (isText && Number(entry.size || 0) <= 65536)
            previewFile.path = String(entry.path || "")
    }

    // Polling every 2 s while open (FILES-47, D-277) + devices/places refresh.
    property int pollTick: 0
    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            root.pollTick += 1
            if (!root.menuShown && !root.opsActive)
                root.refreshQuiet()
            if (root.pollTick % 2 === 0) {
                root.refreshDevices()
                root.refreshPlaces()
            }
        }
    }

    Timer {
        id: searchDebounce
        interval: 350
        repeat: false
        onTriggered: {
            if (root.deepMode)
                root.startDeepSearch()
        }
    }

    Timer {
        id: noticeTimer
        interval: 5000
        repeat: false
        onTriggered: root.noticeVisible = false
    }

    Timer {
        id: opsFinishTimer
        interval: 6000
        repeat: false
        onTriggered: {
            if (!root.opsActive) {
                root.opsFinished = false
                root.opsErrors = []
            }
        }
    }
}
