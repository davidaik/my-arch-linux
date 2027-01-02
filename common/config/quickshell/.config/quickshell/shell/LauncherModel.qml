pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Levendist.js" as Levendist

// What the launcher shows and does, without its look (LAUNCH-1…12, D-354). The
// styles LauncherShelf.qml and LauncherStage.qml draw it; Settings draws them
// with a model of its own as a preview. Result semantics, prefixes and actions
// come from the dots-hyprland launcher (D-212, D-221).
//
// dots LauncherSearch.qml parity (Settings → Services → Search, D-212):
// configurable prefixes for actions (/), apps (> fixed dots default),
// clipboard history (;), emojis (:), math (=), shell command ($) and web
// search (?); default actions appear without a prefix; "sloppy" mode scores
// with Levenshtein distance (Levendist.js).
Item {
    id: root

    property bool active: false
    property string style: ShellSettings.launcherStyle

    // dots search.prefix.app — fixed (not exposed by dots ServicesConfig).
    readonly property string appPrefix: ">"

    property string query: ""
    // The selection is in the recent apps or in the results below them.
    property bool inRecent: false
    property int selectedIndex: 0
    // Open windows, read when the launcher opens: titles change all the time,
    // and a live list would rebuild the results under the selection.
    property var windows: []
    property var runningIds: ({})
    // App whose menu is open (LAUNCH-10), and the selected menu row.
    property var menuEntry: null
    property int menuIndex: 0
    property point menuPos
    property var clipboardEntries: []
    property var emojiLines: []
    property string mathResult: ""
    // Open windows instead of apps: the Windows button, which has no prefix.
    property bool windowMode: false
    readonly property string mode: windowMode ? "windows" : prefixType
    readonly property bool browsing: query === "" && !windowMode
    readonly property bool gridMode: browsing && style === "shelf"
        && ShellSettings.launcherLayout === "grid"
    readonly property var recentEntries: {
        if (!ShellSettings.launcherShowRecent)
            return []
        return LauncherHistory.recentIds.map(id => apps.find(app => app.id === id))
            .filter(app => app).slice(0, ShellSettings.launcherRecentCount).map(appEntry)
    }
    readonly property bool showRecent: browsing && recentEntries.length > 0
        // An open category fills the whole screen in Stage.
        && (style === "shelf" || category === "")
    readonly property var selectedEntry: (inRecent ? recentEntries : results)[selectedIndex] || null

    // --- Modes and categories (LAUNCH-11, LAUNCH-12, D-354) -------------------

    readonly property var modes: [
        { key: "default", label: "Apps", icon: "apps" },
        { key: "windows", label: "Windows", icon: "select_window" },
        { key: "clipboard", label: "Clipboard", icon: "content_paste", prefix: ShellSettings.searchPrefixClipboard },
        { key: "emojis", label: "Emoji", icon: "mood", prefix: ShellSettings.searchPrefixEmojis },
        { key: "math", label: "Math", icon: "calculate", prefix: ShellSettings.searchPrefixMath },
        { key: "shell", label: "Command", icon: "terminal", prefix: ShellSettings.searchPrefixShellCommand }
    ].filter(item => item.prefix !== "")

    readonly property string modeIcon: ({ action: "settings_suggest", app: "apps",
        web: "travel_explore" })[mode]
        || (mode === "default" ? "search" : modes.find(item => item.key === mode)?.icon || "search")

    // Keeps what was typed and only changes the prefix.
    function setMode(item) {
        var text = itemQuery
        windowMode = item.key === "windows"
        query = (item.prefix || "") + text
    }

    // Main categories of the freedesktop menu specification.
    readonly property var categoryGroups: [
        { key: "internet", label: "Internet", icon: "public", names: ["Network"] },
        { key: "office", label: "Office", icon: "description", names: ["Office"] },
        { key: "development", label: "Development", icon: "code", names: ["Development"] },
        { key: "media", label: "Media", icon: "play_circle", names: ["AudioVideo", "Audio", "Video"] },
        { key: "graphics", label: "Graphics", icon: "palette", names: ["Graphics"] },
        { key: "games", label: "Games", icon: "sports_esports", names: ["Game"] },
        { key: "education", label: "Education", icon: "school", names: ["Education", "Science"] },
        { key: "system", label: "System", icon: "memory", names: ["System", "Settings", "Utility"] }
    ]
    property string category: ""
    readonly property var categories: [{ key: "", label: "All", icon: "apps" }].concat(
        categoryGroups.filter(group => apps.some(app => inCategory(app, group.key))),
        apps.some(app => inCategory(app, "other"))
            ? [{ key: "other", label: "Other", icon: "category" }] : [])
    readonly property string categoryLabel: categories.find(item => item.key === category)?.label || ""

    function categoryKeys(app) {
        var names = Array.from(app.categories || [])
        return categoryGroups.filter(group => group.names.some(name => names.includes(name)))
            .map(group => group.key)
    }
    function inCategory(app, key) {
        var keys = categoryKeys(app)
        return key === "" || (key === "other" ? keys.length === 0 : keys.includes(key))
    }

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
            if (seen[id] || ShellSettings.launcherHiddenApps.indexOf(id) >= 0)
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
    // Sections of the results: { title, entries }. The best app stands alone as
    // `hero` in front of them, so Enter opens it (D-352).
    readonly property var hero: !browsing && mode === "default" && !/^\d/.test(query)
        ? appEntries(query)[0] || null : null
    readonly property var sections: {
        var q = query
        if (windowMode)
            return [{ title: "", entries: windowEntries(q) }]
        if (browsing)
            return [{ title: "", entries: apps.filter(app => inCategory(app, category)).map(appEntry) }]
        switch (prefixType) {
        case "clipboard":
            return [{ title: "", entries: clipboardEntriesFor(cleanPrefix(q, ShellSettings.searchPrefixClipboard)) }]
        case "emojis":
            return [{ title: "", entries: emojiEntries(cleanPrefix(q, ShellSettings.searchPrefixEmojis)) }]
        case "app":
            return [{ title: "", entries: appEntries(cleanPrefix(q, appPrefix)) }]
        case "action":
            return [{ title: "", entries: actionEntries() }]
        case "math":
            return [{ title: "", entries: mathResult !== "" ? [mathEntry()] : [] }]
        case "shell":
        case "web":
            return [{ title: "", entries: [prefixType === "web" ? webEntry(q) : commandEntry(q)]
                .filter(entry => entry.name !== "") }]
        }
        var math = mathResult !== "" ? [mathEntry()] : []
        var number = /^\d/.test(q)
        return [
            { title: "Result", entries: number ? math : [] },
            { title: "Open windows", entries: ShellSettings.launcherShowWindows && q.trim().length > 1
                ? windowEntries(q) : [] },
            { title: hero ? "Other apps" : "Apps", entries: appEntries(q).slice(hero ? 1 : 0) },
            { title: "Use the text", entries: (number ? [] : math).concat(actionEntries(),
                [commandEntry(q), webEntry(q)]) }
        ].filter(section => section.entries.length > 0)
    }
    readonly property var results: (hero ? [hero] : []).concat(...sections.map(section => section.entries))

    // Position of the first entry of a section in `results`.
    function sectionStart(index) {
        var start = hero ? 1 : 0
        for (var i = 0; i < index; i++)
            start += sections[i].entries.length
        return start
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

    function appActionEntry(app, action) {
        return {
            name: String(action.name || ""),
            iconName: String(action.icon || ""),
            iconType: "system",
            execute: (function (entryAction) {
                return function () {
                    LauncherHistory.record(app.id)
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
                    actionList.push(appActionEntry(app, app.actions[i]))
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
            category: categoryGroups.find(group => group.key === categoryKeys(app)[0])?.label || "",
            // For an app without an icon in the icon theme (LAUNCH-4).
            symbol: app.id === "files" ? "folder"
                : categoryGroups.find(group => group.key === categoryKeys(app)[0])?.icon || "apps",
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
            // Up to 60 % more for apps used often and recently (LAUNCH-9).
            if (ShellSettings.launcherRankByUsage) {
                for (var n = 0; n < scored.length; n++) {
                    var used = LauncherHistory.usage(scored[n].app.id)
                    scored[n].score *= 1 + 0.6 * used / (used + 3)
                }
            }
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

    function readWindows() {
        var list = []
        var running = {}
        for (var toplevel of AppWindows.currentToplevels()) {
            var resolved = AppWindows.windowKeyEntry(toplevel)
            var app = resolved.entry
            if (app)
                running[app.id] = true
            var workspace = String(toplevel.workspace?.name || "")
            list.push({
                address: String(toplevel.address || ""),
                title: String(toplevel.title || ""),
                appName: app ? String(app.name) : AppWindows.windowAppId(toplevel),
                icon: app ? String(app.icon || "") : "",
                place: workspace.startsWith("special") ? "Special workspace"
                    : "Workspace " + workspace
            })
        }
        windows = list
        runningIds = running
    }

    // Windows whose title or app name contains every word (LAUNCH-8).
    function windowEntries(q) {
        var text = q.trim().toLowerCase()
        var words = text.split(/\s+/)
        return windows.filter(w => {
            var haystack = (w.appName + " " + w.title).toLowerCase()
            return w.address !== "" && words.every(word => haystack.includes(word))
        }).map(w => ({
            type: [w.appName, w.place].filter(part => part !== "").join(" · "),
            fontType: "normal",
            name: w.title || w.appName,
            rawValue: "",
            iconName: w.icon,
            iconType: "system",
            verb: "Switch",
            blurImage: false,
            actions: [],
            execute: () => ShellState.focusWindow(w.address)
        }))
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
        LauncherHistory.record(app.id)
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

    // --- Selection (LAUNCH-3) ------------------------------------------------

    // The style: itemAt(recent, index) and reveal(recent, index).
    property var view: null

    function select(recent, index) {
        inRecent = recent
        selectedIndex = index
        view?.reveal(recent, index)
    }

    function resetSelection() {
        inRecent = showRecent && category === ""
        selectedIndex = 0
    }

    // Up and down: one entry in search results, the nearest tile above or below
    // while browsing. Goes around the ends.
    function moveSelection(delta) {
        if (menuEntry) {
            menuIndex = (menuIndex + delta + menuRows.length) % menuRows.length
            return
        }
        var count = results.length
        if (count === 0)
            return
        if (!browsing) {
            select(false, (selectedIndex + delta + count) % count)
            return
        }
        var next = tileBeyond(delta)
        if (next)
            select(next.recent, next.index)
        else if (delta < 0)
            select(false, count - 1)
        else
            select(showRecent, 0)
    }

    function tileBeyond(delta) {
        var from = view?.itemAt(inRecent, selectedIndex)
        if (!from)
            return null
        var best = null
        var total = results.length + (showRecent ? recentEntries.length : 0)
        for (var i = 0; i < total; i++) {
            var recent = showRecent && i < recentEntries.length
            var index = showRecent && !recent ? i - recentEntries.length : i
            var item = view.itemAt(recent, index)
            if (!item || item === from)
                continue
            var p = item.mapToItem(from, item.width / 2, item.height / 2)
            var dy = (p.y - from.height / 2) * delta
            if (dy < Math.min(from.height, item.height) / 2)
                continue
            // The nearest row first, then the nearest column.
            var distance = dy * 10 + Math.abs(p.x - from.width / 2)
            if (!best || distance < best.distance)
                best = { recent: recent, index: index, distance: distance }
        }
        return best
    }

    // Left and right among tiles; false leaves the key to the text field.
    function moveSideways(delta) {
        if (menuEntry)
            return true
        if (!browsing)
            return false
        var count = (inRecent ? recentEntries : results).length
        select(inRecent, Math.max(0, Math.min(count - 1, selectedIndex + delta)))
        return true
    }

    function movePage(delta) {
        if (menuEntry || results.length === 0)
            return
        if (!browsing) {
            select(false, Math.max(0, Math.min(results.length - 1, selectedIndex + delta * 8)))
            return
        }
        for (var i = 0; i < 4; i++) {
            var next = tileBeyond(delta)
            if (next)
                select(next.recent, next.index)
        }
    }

    // Ctrl+Tab: the next category.
    function moveCategory(delta) {
        var at = categories.findIndex(item => item.key === category)
        category = categories[(at + delta + categories.length) % categories.length].key
    }

    // Scrolls `flick` as little as needed to show `item`.
    function revealIn(flick, item) {
        if (!item)
            return
        var top = item.mapToItem(flick.contentItem, 0, 0).y
        flick.contentY = Math.max(0, Math.min(top, Math.max(flick.contentY,
            top + item.height - flick.height)))
    }

    // dots SearchBar: closes the launcher and starts the region search.
    function openLens() {
        ShellState.closeOverlay()
        Quickshell.execDetached(["qs", "-c", "shell", "ipc", "call", "region", "search"])
    }

    // --- App menu (LAUNCH-10, D-353) -----------------------------------------

    readonly property var menuRows: {
        var entry = menuEntry
        if (!entry)
            return []
        var id = entry.id
        var rows = [{
            icon: "open_in_new",
            title: runningIds[id] ? "Open new window" : "Open",
            run: () => root.activate(entry)
        }]
        for (let action of entry.actions.slice(0, 4))
            rows.push({
                icon: "chevron_right",
                title: action.name,
                run: () => root.activate(action)
            })
        var pinned = ShellSettings.isPinned(id)
        rows.push({
            icon: "push_pin",
            title: pinned ? "Unpin from dock" : "Pin to dock",
            run: () => ShellSettings.togglePin(id)
        })
        if (ShellSettings.launcherShowRecent && LauncherHistory.apps[id])
            rows.push({
                icon: "history_off",
                title: "Remove from recent apps",
                run: () => LauncherHistory.remove(id)
            })
        rows.push({
            icon: "visibility_off",
            title: "Hide from launcher",
            run: () => ShellSettings.setLauncherAppHidden(id, true)
        })
        return rows
    }

    function openMenu(entry, item, x, y) {
        if (!entry || entry.type !== "App")
            return
        menuPos = item.mapToItem(null, x, y)
        menuIndex = 0
        menuEntry = entry
    }

    // From the keyboard: at the selected app.
    function openSelectedMenu() {
        var item = view?.itemAt(inRecent, selectedIndex)
        if (item)
            openMenu(selectedEntry, item, item.width / 2, item.height / 2)
    }

    function runMenuRow(index) {
        var row = menuRows[index]
        menuEntry = null
        row.run()
    }

    function dismiss() {
        if (menuEntry)
            menuEntry = null
        else
            ShellState.closeOverlay()
    }

    function reset() {
        query = ""
        mathResult = ""
        windowMode = false
        category = ""
        menuEntry = null
        readWindows()
        resetSelection()
        view?.reveal(true, 0)
        refreshClipboard()
    }

    onQueryChanged: {
        menuEntry = null
        resetSelection()
        mathResult = ""
        mathTimer.restart()
        if (prefixType === "clipboard")
            refreshClipboard()
    }
    onResultsChanged: {
        // dots SearchWidget resets the selection to the first result whenever
        // the result model changes.
        resetSelection()
    }
    onRecentEntriesChanged: if (inRecent && selectedIndex >= recentEntries.length) resetSelection()

    onActiveChanged: if (active) reset()
    Component.onCompleted: {
        if (active)
            reset()
        else
            resetSelection()
    }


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
}
