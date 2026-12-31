import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens
import "shared/Levendist.js" as Levendist

// App launcher (LAUNCH-1…5, SHELL-2; search prefixes — D-212): centred overlay
// on the active monitor, opened by Super+Space through the shell IPC, closes
// on Esc, click outside or after launching. Search field focused on open;
// empty query lists applications alphabetically; Up/Down select, Enter or
// click runs the selected result; Terminal applications start in foot
// (LAUNCH-4).
//
// dots-hyprland LauncherSearch.qml parity (Settings → Services → Search,
// D-212): configurable prefixes for actions (/), apps (> fixed dots default),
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

    property string query: ""
    property int selectedIndex: 0
    property var clipboardEntries: []
    property var emojiLines: []
    property string mathResult: ""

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

    readonly property var apps: {
        var list = DesktopEntries.applications.values.slice()
        list.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return list
    }

    readonly property var results: {
        var q = String(query || "")
        var type = prefixType
        if (q === "" || type === "app" && q === appPrefix)
            return appResults("")
        if (type === "clipboard")
            return clipboardResults(cleanPrefix(q, ShellSettings.searchPrefixClipboard))
        if (type === "emojis")
            return emojiResults(cleanPrefix(q, ShellSettings.searchPrefixEmojis))

        var list = []
        var startsNumber = /^\d/.test(q)
        var mathPrefix = ShellSettings.searchPrefixMath !== "" && q.startsWith(ShellSettings.searchPrefixMath)
        var shellPrefix = ShellSettings.searchPrefixShellCommand !== "" && q.startsWith(ShellSettings.searchPrefixShellCommand)
        var webPrefix = ShellSettings.searchPrefixWebSearch !== "" && q.startsWith(ShellSettings.searchPrefixWebSearch)
        var mathObj = mathResult !== "" ? mathResultObject() : null
        var cmdObj = commandResult(q)
        var webObj = webResult(q)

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

        list = list.concat(appResults(cleanPrefix(q, appPrefix)))
        list = list.concat(actionResults())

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

    function appResult(app) {
        return {
            kind: "app",
            name: String(app.name || app.id || ""),
            comment: String(app.comment || ""),
            icon: String(app.icon || ""),
            iconText: "",
            app: app
        }
    }

    function appResults(searchText) {
        var q = String(searchText || "").trim().toLowerCase()
        if (q === "")
            return apps.map(appResult)
        var scored = []
        if (ShellSettings.searchSloppy) {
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
        scored.sort(function (a, b) {
            if (b.score !== a.score)
                return b.score - a.score
            return String(a.app.name || "").toLowerCase().localeCompare(String(b.app.name || "").toLowerCase())
        })
        var out = []
        for (var k = 0; k < scored.length; k++)
            out.push(appResult(scored[k].app))
        return out
    }

    function clipboardResults(searchText) {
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
            var preview = tab >= 0 ? raw.substring(tab + 1) : ""
            var isImage = preview.indexOf("[[ binary") === 0
                || preview.indexOf("binary data") >= 0
                || /image\//.test(preview)
            var name = isImage ? "Image" : preview
            var score = 1
            if (q !== "") {
                score = sloppy
                    ? Levendist.computeTextMatchScore(name.toLowerCase(), q)
                    : fuzzyScore(name, q)
                if (sloppy ? score <= 0.2 : score <= 0)
                    continue
            }
            scored.push({ raw: raw, name: name, score: score })
        }
        scored.sort(function (a, b) { return b.score - a.score })
        var out = []
        for (var j = 0; j < scored.length; j++) {
            out.push({
                kind: "clipboard",
                name: scored[j].name,
                comment: "Clipboard",
                icon: "content_paste",
                iconText: "",
                raw: scored[j].raw
            })
        }
        return out
    }

    function emojiResults(searchText) {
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
        scored.sort(function (a, b) { return b.score - a.score })
        var out = []
        for (var k = 0; k < scored.length; k++) {
            var line = String(scored[k].line).trim()
            var space = line.indexOf(" ")
            var emoji = space >= 0 ? line.substring(0, space) : line
            var words = space >= 0 ? line.substring(space + 1) : emoji
            out.push({
                kind: "emoji",
                name: words,
                comment: "Emoji",
                icon: "",
                iconText: emoji,
                copy: emoji
            })
        }
        return out
    }

    function mathResultObject() {
        return {
            kind: "math",
            name: mathResult,
            comment: "Math result",
            icon: "calculate",
            iconText: ""
        }
    }

    function commandResult(q) {
        var cleaned = cleanPrefix(q, ShellSettings.searchPrefixShellCommand).replace("file://", "")
        return {
            kind: "command",
            name: cleaned,
            comment: "Command",
            icon: "terminal",
            iconText: ""
        }
    }

    function webResult(q) {
        var cleaned = cleanPrefix(q, ShellSettings.searchPrefixWebSearch).trim()
        return {
            kind: "web",
            name: cleaned,
            comment: "Web search",
            icon: "travel_explore",
            iconText: ""
        }
    }

    function actionResults() {
        var q = String(query || "")
        var prefix = ShellSettings.searchPrefixAction
        if (prefix === "")
            return []
        var out = []
        for (var i = 0; i < actionNames.length; i++) {
            var actionString = prefix + actionNames[i]
            if (actionString.indexOf(q) === 0 || q.indexOf(actionString) === 0) {
                out.push({
                    kind: "action",
                    name: q.indexOf(actionString) === 0 ? q : actionString,
                    comment: "Action",
                    icon: "settings_suggest",
                    iconText: "",
                    actionName: actionNames[i]
                })
            }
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

    function activate(result) {
        if (!result)
            return
        ShellState.closeOverlay()
        switch (result.kind) {
        case "app":
            launch(result.app)
            break
        case "clipboard":
            copyClipboard(result.raw)
            break
        case "emoji":
            Quickshell.clipboardText = String(result.copy || "")
            break
        case "math":
            Quickshell.clipboardText = String(result.name || "")
            break
        case "command":
            runCommand(String(result.name || ""))
            break
        case "web":
            openWeb(String(result.name || ""))
            break
        case "action":
            runAction(String(result.actionName || ""))
            break
        }
    }

    function copyClipboard(raw) {
        var tab = String(raw || "").indexOf("\t")
        var id = tab >= 0 ? raw.substring(0, tab) : raw
        if (!/^[0-9]+$/.test(String(id)))
            return
        Quickshell.execDetached(["sh", "-c", "cliphist decode " + id + " | wl-copy"])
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
        if (results.length === 0)
            return
        selectedIndex = ((selectedIndex + delta) % results.length + results.length) % results.length
        list.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    function reset() {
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
        if (selectedIndex >= results.length)
            selectedIndex = Math.max(0, results.length - 1)
    }

    onIsOpenChanged: {
        if (isOpen)
            reset()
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

    // --- Scrim + card -------------------------------------------------------

    Rectangle {
        anchors.fill: parent
        color: Theme.c.colScrim50

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeOverlay()
        }

        Rectangle {
            id: card
            width: Math.min(560, parent.width - Tokens.gapHuge * 2)
            height: Math.min(parent.height - Tokens.gapHuge * 4, cardColumn.implicitHeight + Tokens.gapLarge * 2)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.min(120, parent.height * 0.12)
            radius: Tokens.radiusVeryLarge
            color: Theme.c.colLayer0
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            // swallow clicks so they do not reach the scrim
            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: cardColumn
                anchors.fill: parent
                anchors.margins: Tokens.gapLarge
                spacing: Tokens.gapMedium

                // Search field (360 px per D-46, shrinks on narrow screens)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: Math.min(Tokens.searchWidth, card.width - Tokens.gapLarge * 2)
                    Layout.maximumWidth: Tokens.searchWidth
                    Layout.minimumHeight: Tokens.touchTarget
                    radius: Tokens.radiusSmall
                    color: Theme.c.colLayer1
                    border.width: 2
                    border.color: searchInput.activeFocus ? Theme.c.colPrimary : Theme.c.colLayer1Border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.rightMargin: Tokens.gapMedium
                        spacing: Tokens.gapSmall

                        Icon {
                            name: "search"
                            size: Tokens.iconSize
                            color: Theme.c.colSubtext
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search, calculate or run"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            focus: root.isOpen
                            selectByMouse: true
                            color: Theme.c.colOnLayer1
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                            font.weight: Tokens.weightBody
                            onTextEdited: {
                                root.query = text
                                root.selectedIndex = 0
                                list.positionViewAtBeginning()
                            }
                            onAccepted: {
                                if (root.results.length > 0)
                                    root.activate(root.results[root.selectedIndex])
                            }
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onEscapePressed: ShellState.closeOverlay()
                        }
                    }
                }

                // Results
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(Math.max(1, root.results.length) * 50, 300)
                    visible: root.results.length > 0
                    clip: true
                    spacing: 2
                    model: root.results
                    currentIndex: root.selectedIndex

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.selectedIndex

                        width: list.width
                        height: Math.max(Tokens.touchTarget, rowContent.implicitHeight + Tokens.gapSmall * 2)
                        radius: Tokens.radiusSmall
                        color: selected
                            ? Theme.c.colLayer2
                            : (rowMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Theme.c.colPrimary

                        RowLayout {
                            id: rowContent
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.gapMedium
                            anchors.rightMargin: Tokens.gapMedium
                            spacing: Tokens.gapMedium

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: Tokens.radiusVerySmall
                                color: Theme.c.colLayer1

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    source: rowItem.modelData.icon && !rowItem.modelData.iconText
                                        ? Quickshell.iconPath(rowItem.modelData.icon, true) : ""
                                    visible: source !== ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: String(rowItem.modelData.iconText || "") !== ""
                                    text: rowItem.modelData.iconText || ""
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                                    textFormat: Text.PlainText
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    visible: String(rowItem.modelData.iconText || "") === ""
                                        && (!rowItem.modelData.icon
                                            || Quickshell.iconPath(rowItem.modelData.icon, true) === "")
                                    name: "apps"
                                    size: Tokens.iconSize
                                    color: Theme.c.colSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData.name || rowItem.modelData.id || ""
                                    elide: Text.ElideRight
                                    color: Theme.c.colOnLayer1
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: String(rowItem.modelData.comment || "") !== ""
                                    text: rowItem.modelData.comment || ""
                                    elide: Text.ElideRight
                                    color: Theme.c.colSubtext
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedIndex = rowItem.index
                                root.activate(rowItem.modelData)
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.results.length === 0
                    text: root.query.trim() === "" ? "No applications found" : "No results"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
