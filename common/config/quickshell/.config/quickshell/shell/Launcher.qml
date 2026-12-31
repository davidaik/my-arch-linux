pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import "shared"
import "shared/Tokens.js" as Tokens
import "shared/Levendist.js" as Levendist

// App launcher (LAUNCH-1…5, SHELL-2; search prefixes — D-212; dots launcher
// UI parity — D-221): full-screen transparent overlay on the active monitor,
// opened by Super+Space through the shell IPC, closes on Esc, click outside
// or after launching. The floating pill search widget, result rows, icon
// badges, action buttons and result entry model are an own-code port of the
// dots-hyprland `ii` launcher (overview SearchWidget / SearchBar / SearchItem
// + LauncherSearch): pill text field (210 px collapsed → 360 px expanded; LAUNCH-3
// keeps results visible so it opens expanded), colBackgroundSurfaceContainer
// surface with elevation shadow, prefix shape
// badge, ToolbarTextField placeholder "Search, calculate or run", Google Lens
// button, 1 px outline separator, 15-result ListView (600 px cap, 10 px
// margins, 2 px spacing), RippleButton rows with the type label (hidden for
// apps), matched-letter highlighting, icons (system 35 px / Material 30 px /
// big emoji text), clipboard image previews + link favicons + copied
// checkmark, verb hint (Open/Copy/Run/Search) and up to four per-result
// action buttons with tooltips, Tab completion and Shift+Delete clipboard
// delete. Empty query still lists applications alphabetically (LAUNCH-3);
// Terminal=true applications start in foot (LAUNCH-4).
//
// dots LauncherSearch.qml parity (Settings → Services → Search, D-212):
// configurable prefixes for actions (/), apps (> fixed dots default),
// clipboard history (;), emojis (:), math (=), shell command ($) and web
// search (?); default actions appear without a prefix; "sloppy" mode scores
// with Levenshtein distance (Levendist.js).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "launcher"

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
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-launcher"

    // dots search.prefix.app — fixed (not exposed by dots ServicesConfig).
    readonly property string appPrefix: ">"

    // dots SearchWidget.typingResultLimit.
    readonly property int typingResultLimit: Tokens.launcherResultsLimit

    property string query: ""
    property int selectedIndex: 0
    property var clipboardEntries: []
    property var emojiLines: []
    property string mathResult: ""
    // dots SearchBar.animateWidth: false while closed, true while open so the
    // pill width transition runs on typing.
    property bool animateWidth: false

    // dots SearchWidget.showResults is `searchingText != ""`; LAUNCH-3 keeps
    // the alphabetical app list when the query is empty, so the results area
    // stays visible whenever there is something to show.
    readonly property bool showResults: String(query || "") !== ""
        || apps.length > 0
    readonly property var displayResults: results.slice(0, typingResultLimit)
    // Query with one known prefix removed — the highlight query dots
    // SearchWidget passes to SearchItem (StringUtils.cleanOnePrefix).
    readonly property string itemQuery: cleanOnePrefix(String(query || ""))

    // dots SearchBar.SearchPrefixType; prefix order matches dots SearchBar.
    readonly property string prefixType: {
        var q = String(query || "")
        if (ShellSettings.searchPrefixAction !== "" && q.startsWith(ShellSettings.searchPrefixAction))
            return "action"
        if (q.startsWith(root.appPrefix))
            return "app"
        if (ShellSettings.searchPrefixClipboard !== "" && q.startsWith(ShellSettings.searchPrefixClipboard))
            return "clipboard"
        if (ShellSettings.searchPrefixEmojis !== "" && q.startsWith(ShellSettings.searchPrefixEmojis))
            return "emojis"
        if (ShellSettings.searchPrefixMath !== "" && q.startsWith(ShellSettings.searchPrefixMath))
            return "math"
        if (ShellSettings.searchPrefixShellCommand !== "" && q.startsWith(ShellSettings.searchPrefixShellCommand))
            return "shell"
        if (ShellSettings.searchPrefixWebSearch !== "" && q.startsWith(ShellSettings.searchPrefixWebSearch))
            return "web"
        return "default"
    }

    readonly property var actionNames: ["dark", "light", "wallpaper", "wipeclipboard", "reload"]

    // dots AppSearch dedupes applications by id and keeps the alphabetical
    // order used by LAUNCH-3 on an empty query.
    readonly property var apps: {
        var list = DesktopEntries.applications.values.slice()
        var seen = {}
        list = list.filter(function (app) {
            var id = String(app.id || "")
            if (seen[id])
                return false
            seen[id] = true
            return true
        })
        list.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return list
    }

    // Result entries follow the dots LauncherSearchResult shape: type ("App",
    // "#id", "Emoji", "Math result", "Command", "Web search", "Action"),
    // fontType, name, rawValue, iconType/iconName, verb, actions and execute.
    readonly property var results: {
        var q = String(query || "")
        var type = prefixType
        if (q === "" || type === "app" && q === appPrefix)
            return appEntries("")
        if (type === "clipboard")
            return clipboardEntriesFor(cleanPrefix(q, ShellSettings.searchPrefixClipboard))
        if (type === "emojis")
            return emojiEntries(cleanPrefix(q, ShellSettings.searchPrefixEmojis))

        var list = []
        var startsNumber = /^\d/.test(q)
        var mathPrefix = ShellSettings.searchPrefixMath !== "" && q.startsWith(ShellSettings.searchPrefixMath)
        var shellPrefix = ShellSettings.searchPrefixShellCommand !== "" && q.startsWith(ShellSettings.searchPrefixShellCommand)
        var webPrefix = ShellSettings.searchPrefixWebSearch !== "" && q.startsWith(ShellSettings.searchPrefixWebSearch)
        var mathObj = mathResult !== "" ? mathEntry() : null
        var cmdObj = commandEntry(q)
        var webObj = webEntry(q)

        // Prioritised by prefix (dots LauncherSearch.qml).
        if (startsNumber || mathPrefix) {
            if (mathObj)
                list.push(mathObj)
        } else if (shellPrefix) {
            if (cmdObj.name !== "")
                list.push(cmdObj)
        } else if (webPrefix) {
            if (webObj.name !== "")
                list.push(webObj)
        }

        list = list.concat(appEntries(cleanPrefix(q, appPrefix)))
        list = list.concat(actionEntries())

        // dots search.prefix.showDefaultActionsWithoutPrefix default true.
        if (!shellPrefix && cmdObj.name !== "")
            list.push(cmdObj)
        if (!startsNumber && !mathPrefix && mathObj)
            list.push(mathObj)
        if (!webPrefix && webObj.name !== "")
            list.push(webObj)
        return list
    }

    function cleanPrefix(text, prefix) {
        var s = String(text || "")
        if (prefix !== "" && s.startsWith(prefix))
            return s.slice(prefix.length)
        return s
    }

    // dots StringUtils.cleanOnePrefix over the configured search prefixes.
    function cleanOnePrefix(text) {
        var s = String(text || "")
        var prefixes = [
            ShellSettings.searchPrefixAction,
            root.appPrefix,
            ShellSettings.searchPrefixClipboard,
            ShellSettings.searchPrefixEmojis,
            ShellSettings.searchPrefixMath,
            ShellSettings.searchPrefixShellCommand,
            ShellSettings.searchPrefixWebSearch
        ]
        for (var i = 0; i < prefixes.length; i++) {
            var prefix = String(prefixes[i] || "")
            if (prefix !== "" && s.startsWith(prefix))
                return s.slice(prefix.length)
        }
        return s
    }

    // dots StringUtils.escapeHtml.
    function escapeHtml(str) {
        if (typeof str !== "string")
            return str
        return str.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;").replace(/'/g, "&#39;")
    }

    // dots SearchItem.highlightContent: underline + primary-colour every query
    // character found in order (independent approximation of the fuzzy match).
    function highlightContent(content, q) {
        var text = String(content || "")
        var query = String(q || "")
        if (query.length === 0 || text === query)
            return escapeHtml(text)
        var prefixTag = "<u><font color=\"" + String(Theme.c.colPrimary) + "\">"
        var suffixTag = "</font></u>"
        var lowerContent = text.toLowerCase()
        var lowerQuery = query.toLowerCase()
        var result = ""
        var lastIndex = 0
        var qIndex = 0
        for (var i = 0; i < text.length && qIndex < query.length; i++) {
            if (lowerContent[i] === lowerQuery[qIndex]) {
                if (i > lastIndex)
                    result += escapeHtml(text.slice(lastIndex, i))
                result += prefixTag + escapeHtml(text[i]) + suffixTag
                lastIndex = i + 1
                qIndex++
            }
        }
        if (lastIndex < text.length)
            result += escapeHtml(text.slice(lastIndex))
        return result
    }

    // dots SearchItem.urls: http(s) links in a result name render favicons.
    function urlsIn(content) {
        var text = String(content || "")
        if (text === "")
            return []
        var matches = text.match(/https?:\/\/[^\s<>"{}|\\^`[\]]+/gi)
        if (!matches)
            return []
        return matches.filter(function (url) { return url.indexOf("…") < 0 })
    }

    // dots Cliphist.entryIsImage / StringUtils.cleanCliphistEntry.
    function cliphistEntryIsImage(entry) {
        return /^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(String(entry || ""))
    }

    function cleanCliphistEntry(entry) {
        return String(entry || "").replace(/^\d+\t/, "")
    }

    // --- dots LauncherSearchResult entry builders ---------------------------

    function appActionEntry(action) {
        return {
            name: String(action.name || ""),
            iconName: String(action.icon || ""),
            iconType: "system",
            execute: (function (entryAction) {
                return function () {
                    if (!entryAction.runInTerminal) {
                        entryAction.execute()
                        return
                    }
                    var tokens = []
                    if (entryAction.command) {
                        for (var i = 0; i < entryAction.command.length; i++)
                            tokens.push(entryAction.command[i])
                    }
                    var cmd = ["foot", "-e"]
                    if (tokens.length > 0)
                        cmd = cmd.concat(tokens)
                    else
                        cmd.push("bash", "-c", String(entryAction.command || ""))
                    Quickshell.execDetached(cmd)
                }
            })(action)
        }
    }

    function appEntry(app) {
        var actionList = []
        try {
            if (app.actions) {
                for (var i = 0; i < app.actions.length; i++)
                    actionList.push(appActionEntry(app.actions[i]))
            }
        } catch (e) {
            actionList = []
        }
        return {
            type: "App",
            fontType: "normal",
            name: String(app.name || app.id || ""),
            rawValue: "",
            iconName: String(app.icon || ""),
            iconType: "system",
            verb: "Open",
            blurImage: false,
            id: String(app.id || ""),
            comment: String(app.comment || ""),
            actions: actionList,
            execute: (function (entryApp) {
                return function () { root.launch(entryApp) }
            })(app)
        }
    }

    function appEntries(searchText) {
        var q = String(searchText || "").trim().toLowerCase()
        var scored = []
        if (q === "") {
            for (var m = 0; m < apps.length; m++)
                scored.push({ app: apps[m], score: 1 })
        } else if (ShellSettings.searchSloppy) {
            // dots AppSearch.qml sloppy mode: score names with Levenshtein.
            for (var i = 0; i < apps.length; i++) {
                var app = apps[i]
                var s = Levendist.computeScore(String(app.name || "").toLowerCase(), q)
                if (s > 0.2)
                    scored.push({ app: app, score: s })
            }
        } else {
            for (var j = 0; j < apps.length; j++) {
                var a = apps[j]
                var name = String(a.name || "")
                var generic = String(a.genericName || "")
                var comment = String(a.comment || "")
                var keywords = a.keywords && a.keywords.length > 0 ? a.keywords.join(" ") : ""
                var score = Math.max(
                    fuzzyScore(name, q),
                    fuzzyScore(generic, q) * 0.8,
                    fuzzyScore(keywords, q) * 0.6,
                    fuzzyScore(comment, q) * 0.5
                )
                if (score > 0)
                    scored.push({ app: a, score: score })
            }
        }
        if (q !== "") {
            scored.sort(function (a, b) {
                if (b.score !== a.score)
                    return b.score - a.score
                return String(a.app.name || "").toLowerCase().localeCompare(String(b.app.name || "").toLowerCase())
            })
        }
        var out = []
        for (var k = 0; k < scored.length; k++)
            out.push(appEntry(scored[k].app))
        return out
    }

    function clipboardEntry(raw, id, name) {
        return {
            type: "#" + id,
            fontType: "normal",
            name: name,
            rawValue: raw,
            iconName: "",
            iconType: "none",
            verb: "",
            blurImage: false,
            actions: [
                {
                    name: "Copy",
                    iconName: "content_copy",
                    iconType: "material",
                    execute: function () { root.copyClipboard(id) }
                },
                {
                    name: "Delete",
                    iconName: "delete",
                    iconType: "material",
                    execute: function () { root.deleteClipboardEntry(raw) }
                }
            ],
            execute: function () { root.copyClipboard(id) }
        }
    }

    function clipboardEntriesFor(searchText) {
        var q = String(searchText || "").trim().toLowerCase()
        var scored = []
        var sloppy = !!ShellSettings.searchSloppy
        var limit = Math.min(clipboardEntries.length, sloppy ? 100 : clipboardEntries.length)
        for (var i = 0; i < limit; i++) {
            var raw = String(clipboardEntries[i] || "")
            var tab = raw.indexOf("\t")
            var id = tab >= 0 ? raw.substring(0, tab) : raw
            if (!/^[0-9]+$/.test(id))
                continue
            var name = cleanCliphistEntry(raw)
            var score = 1
            if (q !== "") {
                score = sloppy
                    ? Levendist.computeTextMatchScore(name.toLowerCase(), q)
                    : fuzzyScore(name, q)
                if (sloppy ? score <= 0.2 : score <= 0)
                    continue
            }
            scored.push({ raw: raw, id: id, name: name, score: score })
        }
        if (q !== "")
            scored.sort(function (a, b) { return b.score - a.score })
        var out = []
        for (var j = 0; j < scored.length; j++)
            out.push(clipboardEntry(scored[j].raw, scored[j].id, scored[j].name))
        return out
    }

    function emojiEntry(line) {
        var trimmed = String(line || "").trim()
        var space = trimmed.indexOf(" ")
        var emoji = space >= 0 ? trimmed.substring(0, space) : trimmed
        var words = space >= 0 ? trimmed.substring(space + 1) : emoji
        return {
            type: "Emoji",
            fontType: "normal",
            name: words,
            rawValue: "",
            iconName: emoji,
            iconType: "text",
            verb: "Copy",
            blurImage: false,
            actions: [],
            execute: (function (value) {
                return function () { Quickshell.clipboardText = value }
            })(emoji)
        }
    }

    function emojiEntries(searchText) {
        var q = String(searchText || "").trim().toLowerCase()
        var scored = []
        var sloppy = !!ShellSettings.searchSloppy
        if (q === "") {
            for (var n = 0; n < emojiLines.length && n < 100; n++)
                scored.push({ line: emojiLines[n], score: 1 })
        } else if (sloppy) {
            for (var i = 0; i < emojiLines.length && i < 100; i++) {
                var s = Levendist.computeTextMatchScore(String(emojiLines[i]).toLowerCase(), q)
                if (s > 0.2)
                    scored.push({ line: emojiLines[i], score: s })
            }
        } else {
            for (var j = 0; j < emojiLines.length; j++) {
                var fs = fuzzyScore(String(emojiLines[j]), q)
                if (fs > 0)
                    scored.push({ line: emojiLines[j], score: fs })
            }
        }
        if (q !== "")
            scored.sort(function (a, b) { return b.score - a.score })
        var out = []
        for (var k = 0; k < scored.length; k++)
            out.push(emojiEntry(scored[k].line))
        return out
    }

    function mathEntry() {
        var value = String(mathResult || "")
        return {
            type: "Math result",
            fontType: "monospace",
            name: value,
            rawValue: "",
            iconName: "calculate",
            iconType: "material",
            verb: "Copy",
            blurImage: false,
            actions: [],
            execute: function () { Quickshell.clipboardText = value }
        }
    }

    function commandEntry(q) {
        var cleaned = cleanPrefix(q, ShellSettings.searchPrefixShellCommand).replace("file://", "").trim()
        return {
            type: "Command",
            fontType: "monospace",
            name: cleaned,
            rawValue: "",
            iconName: "terminal",
            iconType: "material",
            verb: "Run",
            blurImage: false,
            actions: [],
            execute: (function (cmd) {
                return function () { root.runCommand(cmd) }
            })(cleaned)
        }
    }

    function webEntry(q) {
        var cleaned = cleanPrefix(q, ShellSettings.searchPrefixWebSearch).trim()
        return {
            type: "Web search",
            fontType: "normal",
            name: cleaned,
            rawValue: "",
            iconName: "travel_explore",
            iconType: "material",
            verb: "Search",
            blurImage: false,
            actions: [],
            execute: (function (text) {
                return function () { root.openWeb(text) }
            })(cleaned)
        }
    }

    function actionEntry(actionName, displayName) {
        return {
            type: "Action",
            fontType: "normal",
            name: displayName,
            rawValue: "",
            iconName: "settings_suggest",
            iconType: "material",
            verb: "Run",
            blurImage: false,
            actions: [],
            execute: (function (name) {
                return function () { root.runAction(name) }
            })(actionName)
        }
    }

    function actionEntries() {
        var q = String(query || "")
        var prefix = ShellSettings.searchPrefixAction
        if (prefix === "")
            return []
        var out = []
        for (var i = 0; i < actionNames.length; i++) {
            var actionName = actionNames[i]
            var actionString = prefix + actionName
            if (actionString.indexOf(q) === 0 || q.indexOf(actionString) === 0)
                out.push(actionEntry(actionName, q.indexOf(actionString) === 0 ? q : actionString))
        }
        return out
    }

    // Subsequence fuzzy match; rewards prefix, word boundaries and consecutive
    // matches, penalises length slightly. Returns -1 when the query does not
    // match at all.
    function fuzzyScore(text, q) {
        var t = String(text || "").toLowerCase()
        if (q === "")
            return 1
        var ti = 0
        var score = 0
        var streak = 0
        var firstIndex = -1
        for (var qi = 0; qi < q.length; qi++) {
            var ch = q.charAt(qi)
            if (ch === " ")
                continue
            var idx = t.indexOf(ch, ti)
            if (idx < 0)
                return -1
            if (firstIndex < 0)
                firstIndex = idx
            if (idx === 0)
                score += 12
            else if (t.charAt(idx - 1) === " " || t.charAt(idx - 1) === "-" || t.charAt(idx - 1) === "_")
                score += 8
            streak = (idx === ti && qi > 0) ? streak + 1 : 0
            score += 1 + streak * 0.5
            ti = idx + 1
        }
        if (firstIndex === 0)
            score += 6
        score -= t.length * 0.01
        return score
    }

    // Desktop Entry Exec tokenizer: respects double quotes, drops field codes.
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

    function launch(app) {
        if (!app)
            return
        ShellState.closeOverlay()
        if (app.runInTerminal) {
            // LAUNCH-4: Terminal=true applications start in foot.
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

    // dots SearchItem.onClicked: close the overlay, then run the entry.
    function activate(entry) {
        if (!entry)
            return
        ShellState.closeOverlay()
        if (entry.execute)
            entry.execute()
    }

    function copyClipboard(id) {
        if (!/^[0-9]+$/.test(String(id)))
            return
        Quickshell.execDetached(["sh", "-c", "cliphist decode " + id + " | wl-copy"])
    }

    // dots Cliphist.deleteEntry: cliphist delete reads the original list line
    // from stdin to EOF (D-123), then the list refreshes.
    function deleteClipboardEntry(raw) {
        if (deleteProc.running)
            return
        deleteProc.stdinEnabled = true
        deleteProc.pendingLine = String(raw || "")
        deleteProc.running = true
    }

    function runCommand(cmd) {
        var c = String(cmd || "").trim()
        if (c === "")
            return
        if (c.indexOf("sudo") === 0)
            Quickshell.execDetached(["foot", "-e", "bash", "-c", c])
        else
            Quickshell.execDetached(["bash", "-c", c])
    }

    function openWeb(q) {
        var base = String(ShellSettings.searchEngineBaseUrl || "")
        if (base === "")
            return
        var url = base + q
        var sites = ShellSettings.searchExcludedSites || []
        for (var i = 0; i < sites.length; i++)
            url += " -site:" + String(sites[i])
        Qt.openUrlExternally(url)
    }

    function runAction(name) {
        switch (name) {
        case "dark":
            ShellState.setDark(true)
            break
        case "light":
            ShellState.setDark(false)
            break
        case "wallpaper":
            Quickshell.execDetached(["qs", "-c", "shell", "ipc", "call", "shell", "open", "wallpaper"])
            break
        case "wipeclipboard":
            Quickshell.execDetached(["cliphist", "wipe"])
            break
        case "reload":
            Quickshell.execDetached(["qs", "-c", "shell", "ipc", "call", "shell", "reload"])
            break
        }
    }

    function refreshClipboard() {
        if (!clipboardProc.running)
            clipboardProc.running = true
    }

    function calcMath() {
        var q = String(query || "")
        if (q === "") {
            mathResult = ""
            return
        }
        var expr = cleanPrefix(q, ShellSettings.searchPrefixMath).trim()
        // Only run qalc when the expression looks mathematical (dots runs it
        // for every query via nonAppResultsTimer; a digit guard avoids noise).
        if (!/\d/.test(expr)) {
            mathResult = ""
            return
        }
        mathProc.command = ["qalc", "-t", expr]
        mathProc.running = true
    }

    function moveSelection(delta) {
        if (displayResults.length === 0)
            return
        selectedIndex = ((selectedIndex + delta) % displayResults.length + displayResults.length) % displayResults.length
        appResults.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    // dots SearchWidget.cancelSearch/disableExpandAnimation + focus.
    function reset() {
        animateWidth = true
        query = ""
        selectedIndex = 0
        mathResult = ""
        searchInput.text = ""
        refreshClipboard()
        Qt.callLater(function () {
            if (root.isOpen)
                searchInput.forceActiveFocus()
        })
    }

    onQueryChanged: {
        selectedIndex = 0
        mathResult = ""
        mathTimer.restart()
        if (prefixType === "clipboard")
            refreshClipboard()
    }
    onResultsChanged: {
        // dots SearchWidget resets the selection to the first result whenever
        // the result model changes.
        selectedIndex = 0
    }

    onIsOpenChanged: {
        if (isOpen) {
            reset()
        } else {
            // dots Overview.qml: disableExpandAnimation() when closing.
            animateWidth = false
        }
    }
    Component.onCompleted: if (isOpen) reset()

    Timer {
        id: mathTimer
        interval: 30
        repeat: false
        onTriggered: root.calcMath()
    }

    Process {
        id: mathProc
        command: ["qalc", "-t", "1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var text = String(this.text || "").trim()
                if (text !== "")
                    root.mathResult = text.split("\n")[0].trim()
            }
        }
    }

    Process {
        id: clipboardProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                var out = []
                for (var i = 0; i < lines.length && i < 200; i++) {
                    if (lines[i].trim() !== "")
                        out.push(lines[i])
                }
                root.clipboardEntries = out
            }
        }
    }

    Process {
        id: deleteProc
        property string pendingLine: ""
        stdinEnabled: true
        command: ["cliphist", "delete"]
        onStarted: {
            if (pendingLine !== "")
                write(pendingLine + "\n")
            pendingLine = ""
            // cliphist delete drains stdin to EOF before touching the database
            // (D-123): closing stdin lets it finish and exit.
            stdinEnabled = false
        }
        onExited: root.refreshClipboard()
    }

    FileView {
        id: emojiFile
        path: Quickshell.shellPath("assets/emoji.txt")
        printErrors: false
        onLoaded: {
            var lines = String(text() || "").split("\n")
            var out = []
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].trim()
                if (line !== "" && line.charAt(0) !== "#")
                    out.push(line)
            }
            root.emojiLines = out
        }
    }

    // --- dots-hyprland ii launcher (SearchWidget + SearchBar + SearchItem) --

    // Transparent click-outside layer: dots' overview panel has no scrim, the
    // search pill floats over the desktop and outside clicks dismiss it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onClicked: ShellState.closeOverlay()
    }

    Item {
        id: searchWidget
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        implicitWidth: searchWidgetContent.implicitWidth + Tokens.elevationMargin * 2
        implicitHeight: searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2
            + Tokens.elevationMargin * 2

        StyledRectangularShadow {
            target: searchWidgetContent
        }

        Rectangle {
            id: searchWidgetContent
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Tokens.elevationMargin
            }
            clip: true
            implicitWidth: columnLayout.implicitWidth
            implicitHeight: columnLayout.implicitHeight
            radius: searchBar.height / 2 + searchBar.verticalPadding
            color: Theme.c.colBackgroundSurfaceContainer

            Behavior on implicitHeight {
                enabled: root.isOpen && root.showResults
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationDefaultSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                }
            }

            // Swallow clicks on the surface padding so they do not reach the
            // click-outside layer behind it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
            }

            ColumnLayout {
                id: columnLayout
                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 0

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: searchWidgetContent.width
                        height: searchWidgetContent.height
                        radius: searchWidgetContent.radius
                    }
                }

                // --- SearchBar ----------------------------------------------
                RowLayout {
                    id: searchBar
                    property real verticalPadding: 4
                    property alias searchInput: searchInput
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 4
                    Layout.topMargin: verticalPadding
                    Layout.bottomMargin: verticalPadding
                    spacing: 6

                    // Prefix badge: Material shape + symbol switch per
                    // SearchBar.SearchPrefixType in dots.
                    MaterialShapeWrappedMaterialSymbol {
                        id: searchIcon
                        Layout.alignment: Qt.AlignVCenter
                        iconSize: Tokens.launcherSearchIconSize
                        shape: {
                            switch (root.prefixType) {
                            case "action": return MaterialShape.Shape.Pill
                            case "app": return MaterialShape.Shape.Clover4Leaf
                            case "clipboard": return MaterialShape.Shape.Gem
                            case "emojis": return MaterialShape.Shape.Sunny
                            case "math": return MaterialShape.Shape.PuffyDiamond
                            case "shell": return MaterialShape.Shape.PixelCircle
                            case "web": return MaterialShape.Shape.SoftBurst
                            default: return MaterialShape.Shape.Cookie7Sided
                            }
                        }
                        text: {
                            switch (root.prefixType) {
                            case "action": return "settings_suggest"
                            case "app": return "apps"
                            case "clipboard": return "content_paste_search"
                            case "emojis": return "add_reaction"
                            case "math": return "calculate"
                            case "shell": return "terminal"
                            case "web": return "travel_explore"
                            default: return "search"
                            }
                        }
                    }

                    // Pill text field (dots ToolbarTextField, 40 px high,
                    // 210 px collapsed → 360 px expanded).
                    ToolbarTextField {
                        id: searchInput
                        Layout.topMargin: 4
                        Layout.bottomMargin: 4
                        implicitHeight: 40
                        focus: root.isOpen
                        selectByMouse: true
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        placeholderText: "Search, calculate or run"
                        implicitWidth: root.showResults ? Tokens.searchWidth
                            : Tokens.searchWidthCollapsed

                        Behavior on implicitWidth {
                            enabled: root.animateWidth
                            NumberAnimation {
                                duration: Theme.motion(Tokens.durationResize)
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                            }
                        }

                        onTextChanged: root.query = text

                        onAccepted: {
                            if (root.displayResults.length > 0) {
                                var index = Math.min(root.selectedIndex,
                                    root.displayResults.length - 1)
                                root.activate(root.displayResults[index])
                            }
                        }

                        Keys.onDownPressed: root.moveSelection(1)
                        Keys.onUpPressed: root.moveSelection(-1)
                        Keys.onEscapePressed: ShellState.closeOverlay()
                        Keys.onPressed: (event) => {
                            // dots SearchBar: Tab completes the first result.
                            if (event.key === Qt.Key_Tab) {
                                if (root.displayResults.length === 0)
                                    return
                                var tabbedText = String(root.displayResults[0].name || "")
                                root.query = tabbedText
                                searchInput.text = tabbedText
                                root.selectedIndex = 0
                                event.accepted = true
                                return
                            }
                            // dots SearchItem: Shift+Delete runs the entry's
                            // Delete action (clipboard entries).
                            if (event.key === Qt.Key_Delete
                                && event.modifiers === Qt.ShiftModifier) {
                                if (root.displayResults.length === 0)
                                    return
                                var entry = root.displayResults[Math.min(root.selectedIndex,
                                    root.displayResults.length - 1)]
                                var actions = entry && entry.actions ? entry.actions : []
                                for (var i = 0; i < actions.length; i++) {
                                    if (actions[i].name === "Delete") {
                                        actions[i].execute()
                                        event.accepted = true
                                        break
                                    }
                                }
                            }
                        }
                    }

                    // dots SearchBar Google Lens button: closes the shell
                    // surface and runs our region-selector search mode.
                    IconToolbarButton {
                        Layout.topMargin: 4
                        Layout.bottomMargin: 4
                        Layout.rightMargin: 4
                        onClicked: {
                            ShellState.closeOverlay()
                            Quickshell.execDetached(["qs", "-c", "shell", "ipc", "call", "region", "search"])
                        }
                        text: "image_search"

                        StyledToolTip {
                            text: "Google Lens"
                            extraVisibleCondition: true
                        }
                    }
                }

                Rectangle {
                    // Separator
                    visible: root.showResults
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.c.colOutlineVariant
                }

                // --- Search results (dots SearchWidget.appResults) ----------
                ListView {
                    id: appResults
                    visible: root.showResults
                    Layout.fillWidth: true
                    implicitHeight: Math.min(Tokens.launcherResultsMaxHeight,
                        appResults.contentHeight + appResults.topMargin
                        + appResults.bottomMargin)
                    clip: true
                    topMargin: Tokens.launcherResultsMargin
                    bottomMargin: Tokens.launcherResultsMargin
                    spacing: Tokens.launcherResultSpacing
                    model: root.displayResults

                    delegate: Item {
                        id: resultRow
                        required property var modelData
                        required property int index
                        readonly property var entry: modelData
                        readonly property bool isSelected: root.selectedIndex === index
                            || resultButton.hovered
                        readonly property bool isCopiedClipboard: String(entry.rawValue || "") !== ""
                            && String(entry.name || "") === String(Quickshell.clipboardText || "")
                        readonly property string iconKind: String(entry.iconType || "none")
                        readonly property string displayName: String(entry.name || "")
                        readonly property var linkUrls: urlsIn(displayName)
                        readonly property color foregroundColor: isSelected
                            ? Theme.c.colOnPrimaryContainer : Theme.c.m3onSurface
                        readonly property string visibleName: isSelected
                            ? escapeHtml(displayName)
                            : highlightContent(displayName, root.itemQuery)

                        width: ListView.view ? ListView.view.width : 0
                        implicitHeight: rowLayout.implicitHeight + Tokens.launcherItemPadV * 2
                        height: implicitHeight

                        RippleButton {
                            id: resultButton
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.launcherItemHorizontalMargin
                            anchors.rightMargin: Tokens.launcherItemHorizontalMargin
                            focusPolicy: Qt.NoFocus
                            property bool keyboardDown: false
                            buttonRadius: Tokens.radiusNormal
                            colBackground: (down || keyboardDown)
                                ? Theme.c.colPrimaryContainerActive
                                : (isSelected ? Theme.c.colPrimaryContainer
                                    : Tokens.withAlpha(Theme.c.colPrimaryContainer, 0))
                            colBackgroundHover: Theme.c.colPrimaryContainer
                            colRipple: Theme.c.colPrimaryContainerActive
                            contentItem: Item {}

                            onClicked: root.activate(resultRow.entry)

                            RowLayout {
                                id: rowLayout
                                anchors.fill: parent
                                anchors.leftMargin: Tokens.launcherItemPadH
                                anchors.rightMargin: Tokens.launcherItemPadH
                                spacing: iconLoader.sourceComponent === null ? 0
                                    : Tokens.launcherItemGap

                                // Icon: system 35 px, Material 30 px, big text
                                // emoji, or none (dots SearchItem Loader).
                                Loader {
                                    id: iconLoader
                                    active: true
                                    sourceComponent: {
                                        switch (resultRow.iconKind) {
                                        case "material": return materialIconComponent
                                        case "text": return bigTextComponent
                                        case "system": return iconImageComponent
                                        default: return null
                                        }
                                    }
                                }

                                Component {
                                    id: iconImageComponent
                                    IconImage {
                                        source: Quickshell.iconPath(
                                            String(resultRow.entry.iconName || ""),
                                            "image-missing")
                                        implicitWidth: Tokens.launcherSystemIconSize
                                        implicitHeight: Tokens.launcherSystemIconSize
                                    }
                                }

                                Component {
                                    id: materialIconComponent
                                    MaterialSymbol {
                                        text: String(resultRow.entry.iconName || "")
                                        iconSize: Tokens.launcherMaterialIconSize
                                        color: resultRow.foregroundColor
                                    }
                                }

                                Component {
                                    id: bigTextComponent
                                    StyledText {
                                        text: String(resultRow.entry.iconName || "")
                                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                                        color: resultRow.foregroundColor
                                    }
                                }

                                // Main text: type label (hidden for apps),
                                // clipboard checkmark, link favicons, name
                                // with match highlighting and previews.
                                ColumnLayout {
                                    id: contentColumn
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 0

                                    StyledText {
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                        color: resultRow.isSelected
                                            ? Theme.c.colOnPrimaryContainer
                                            : Theme.c.colSubtext
                                        visible: String(resultRow.entry.type || "") !== ""
                                            && resultRow.entry.type !== "App"
                                        text: String(resultRow.entry.type || "")
                                    }

                                    RowLayout {
                                        id: nameRow
                                        spacing: 0

                                        // Copied clipboard entry checkmark.
                                        Loader {
                                            active: resultRow.isCopiedClipboard
                                            visible: active
                                            sourceComponent: Rectangle {
                                                implicitWidth: checkSymbol.implicitHeight
                                                implicitHeight: checkSymbol.implicitHeight
                                                radius: Tokens.radiusFull
                                                color: Theme.c.colPrimary

                                                MaterialSymbol {
                                                    id: checkSymbol
                                                    anchors.centerIn: parent
                                                    text: "check"
                                                    iconSize: Tokens.fontSizeNormal
                                                    color: Theme.c.m3onPrimary
                                                }
                                            }
                                        }

                                        // Favicons for links in the name.
                                        Repeater {
                                            model: root.itemQuery === resultRow.displayName
                                                ? [] : resultRow.linkUrls
                                            Favicon {
                                                required property var modelData
                                                size: nameText.implicitHeight
                                                url: modelData
                                            }
                                        }

                                        StyledText {
                                            id: nameText
                                            Layout.fillWidth: true
                                            textFormat: Text.StyledText
                                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                            font.family: resultRow.entry.fontType === "monospace"
                                                ? Tokens.fontMono : Tokens.fontMain
                                            color: resultRow.foregroundColor
                                            horizontalAlignment: Text.AlignLeft
                                            elide: Text.ElideRight
                                            text: resultRow.visibleName
                                        }
                                    }

                                    // Clipboard image preview.
                                    Loader {
                                        Layout.fillWidth: true
                                        active: String(resultRow.entry.rawValue || "") !== ""
                                            && root.cliphistEntryIsImage(resultRow.entry.rawValue)
                                        visible: active
                                        sourceComponent: CliphistImage {
                                            entry: String(resultRow.entry.rawValue || "")
                                            maxWidth: contentColumn.width
                                            maxHeight: Tokens.launcherClipboardImageMaxHeight
                                            blur: !!resultRow.entry.blurImage
                                        }
                                    }
                                }

                                // Verb hint on the selected row (Open, Copy, Run,
                                // Search; clipboard rows have no verb).
                                StyledText {
                                    Layout.fillWidth: false
                                    visible: resultRow.isSelected
                                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                                    color: Theme.c.colOnPrimaryContainer
                                    horizontalAlignment: Text.AlignRight
                                    text: String(resultRow.entry.verb || "")
                                }

                                // Per-result action buttons (max 4) with
                                // tooltips, e.g. app desktop actions, clipboard
                                // Copy / Delete.
                                RowLayout {
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: Tokens.launcherItemPadV
                                    Layout.bottomMargin: -Tokens.launcherItemPadV
                                    spacing: Tokens.launcherActionButtonGap

                                    Repeater {
                                        model: (resultRow.entry.actions || []).slice(0, 4)

                                        delegate: RippleButton {
                                            id: actionButton
                                            required property var modelData
                                            focusPolicy: Qt.NoFocus
                                            implicitHeight: Tokens.launcherActionButtonSize
                                            implicitWidth: Tokens.launcherActionButtonSize
                                            colBackgroundHover: Theme.c.colSecondaryContainerHover
                                            colRipple: Theme.c.colSecondaryContainerActive

                                            contentItem: Item {
                                                Loader {
                                                    anchors.centerIn: parent
                                                    active: String(actionButton.modelData.iconType
                                                        || "material") === "material"
                                                        || String(actionButton.modelData.iconName
                                                            || "") === ""
                                                    sourceComponent: MaterialSymbol {
                                                        text: String(actionButton.modelData.iconName
                                                            || "") || "video_settings"
                                                        iconSize: Tokens.launcherActionIconSize
                                                        color: resultRow.foregroundColor
                                                    }
                                                }
                                                Loader {
                                                    anchors.centerIn: parent
                                                    active: actionButton.modelData.iconType === "system"
                                                        && String(actionButton.modelData.iconName
                                                            || "") !== ""
                                                    sourceComponent: IconImage {
                                                        source: Quickshell.iconPath(
                                                            String(actionButton.modelData.iconName
                                                                || ""))
                                                        implicitSize: Tokens.iconSize
                                                    }
                                                }
                                            }

                                            onClicked: actionButton.modelData.execute()

                                            StyledToolTip {
                                                text: String(actionButton.modelData.name || "")
                                                extraVisibleCondition: true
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
    }
}
