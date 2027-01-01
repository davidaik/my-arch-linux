import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Keybind cheatsheet (CHEAT-1…3): overlay opened by Super+/ (or the settings
// UI in Phase 7), grouped by category (shell, windows, workspaces, media,
// utilities), generated from the actual Hyprland configuration via
// `hyprctl binds -j` — no separately maintained duplicate list (CHEAT-2).
// Filterable by action or key; Esc closes.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "cheatsheet"
    readonly property var categories: ["Shell", "Windows", "Workspaces", "Media", "Utilities"]

    // Symbol maps ported from dots CheatsheetKeybindsCategory (SETTINGS-2,
    // D-205): macOS-like mod symbols, function-key symbols, mouse symbols.
    readonly property var macSymbolMap: ({
        "Ctrl": "󰘴", "Alt": "󰘵", "Shift": "󰘶", "Space": "󱁐",
        "Tab": "↹", "Equal": "󰇼", "Minus": "", "Print": "",
        "BackSpace": "󰭜", "Delete": "⌦", "Return": "󰌑", "Period": ".",
        "Escape": "⎋"
    })
    readonly property var functionSymbolMap: ({
        "F1": "󱊫", "F2": "󱊬", "F3": "󱊭", "F4": "󱊮", "F5": "󱊯",
        "F6": "󱊰", "F7": "󱊱", "F8": "󱊲", "F9": "󱊳", "F10": "󱊴",
        "F11": "󱊵", "F12": "󱊶"
    })
    readonly property var mouseSymbolMap: ({
        "mouse_up": "󱕐", "mouse_down": "󱕑", "mouse:272": "L󰍽",
        "mouse:273": "R󰍽", "Scroll ↑/↓": "󱕒", "Page_↑/↓": "⇞/⇟"
    })
    function symbolFor(text) {
        var s = String(text || "")
        var map = {
            "Super": ShellSettings.cheatsheetSuperKey,
            "mouse_up": "Scroll ↓", "mouse_down": "Scroll ↑",
            "mouse:272": "LMB", "mouse:273": "RMB",
            "Slash": "/", "Hash": "#", "Return": "Enter"
        }
        if (ShellSettings.cheatsheetUseMacSymbol) {
            for (var k in macSymbolMap) map[k] = macSymbolMap[k]
        }
        if (ShellSettings.cheatsheetUseFnSymbol) {
            for (var f in functionSymbolMap) map[f] = functionSymbolMap[f]
        }
        if (ShellSettings.cheatsheetUseMouseSymbol) {
            for (var m in mouseSymbolMap) map[m] = mouseSymbolMap[m]
        }
        return map[s] !== undefined ? map[s] : s
    }

    property string query: ""
    property var binds: []
    property bool loadFailed: false

    readonly property var sections: {
        var q = String(query || "").trim().toLowerCase()
        var out = []
        for (var c = 0; c < categories.length; c++) {
            var cat = categories[c]
            var rows = []
            for (var i = 0; i < binds.length; i++) {
                var b = binds[i]
                if (b.category !== cat)
                    continue
                if (q !== "") {
                    var hay = (b.combo + " " + b.description + " " + b.dispatcher + " " + b.arg).toLowerCase()
                    if (hay.indexOf(q) < 0)
                        continue
                }
                rows.push(b)
            }
            if (rows.length > 0)
                out.push({ name: cat, rows: rows })
        }
        return out
    }

    readonly property var totalRows: {
        var n = 0
        for (var i = 0; i < sections.length; i++)
            n += sections[i].rows.length
        return n
    }

    function modsFromMask(mask) {
        var parts = []
        var m = Number(mask) || 0
        // Natural user-facing order like dots: Ctrl, Super, Shift, Alt.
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

    function keyLabel(key) {
        var k = String(key || "")
        if (k === "")
            return "?"
        if (k.indexOf("mouse:") === 0 || k.indexOf("mouse_") === 0)
            return k
        if (k.length === 1)
            return k.toUpperCase()
        if (k === "slash")
            return "Slash"
        if (k === "comma")
            return ","
        return k
    }

    function partsFor(bind) {
        var parts = []
        var mods = modsFromMask(bind.modmask)
        for (var i = 0; i < mods.length; i++)
            parts.push(symbolFor(mods[i]))
        parts.push(symbolFor(keyLabel(bind.key)))
        return parts
    }

    function comboFor(bind) {
        return partsFor(bind).join(ShellSettings.cheatsheetSplitButtons ? " + " : " ")
    }

    function categoryFor(bind) {
        var d = String(bind.description || "").toLowerCase()
        if (d.indexOf("shell:") === 0)
            return "Shell"
        if (d.indexOf("windows:") === 0)
            return "Windows"
        if (d.indexOf("workspaces:") === 0 || d.indexOf("workspace:") === 0)
            return "Workspaces"
        if (d.indexOf("media:") === 0)
            return "Media"
        if (d.indexOf("utilities:") === 0)
            return "Utilities"
        // Fallback for earlier descriptions (Phase 4 binds)
        if (d.indexOf("workspace") >= 0)
            return "Workspaces"
        if (d.indexOf("screenshot") >= 0)
            return "Utilities"
        if (d.indexOf("volume") >= 0 || d.indexOf("mute") >= 0
            || d.indexOf("microphone") >= 0 || d.indexOf("brightness") >= 0
            || d.indexOf("media") >= 0)
            return "Media"
        if (d.indexOf("window") >= 0 || d.indexOf("float") >= 0)
            return "Windows"
        if (d.indexOf("terminal") >= 0 || d.indexOf("launcher") >= 0
            || d.indexOf("overview") >= 0 || d.indexOf("clipboard") >= 0
            || d.indexOf("cheatsheet") >= 0 || d.indexOf("control") >= 0
            || d.indexOf("notification") >= 0)
            return "Shell"
        if (bind.submap === "" || bind.submap === undefined)
            return "Utilities"
        return "Utilities"
    }

    function parseBinds(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || "[]"))
        } catch (e) {
            parsed = null
        }
        if (!parsed || parsed.length === undefined) {
            binds = []
            loadFailed = true
            return
        }
        loadFailed = false
        var out = []
        for (var i = 0; i < parsed.length; i++) {
            var b = parsed[i]
            var desc = String(b.description || "")
            var action = desc !== "" ? desc : (String(b.dispatcher || "") + " " + String(b.arg || "")).trim()
            var entry = {
                mods: (Number(b.modmask) || 0),
                key: String(b.key || ""),
                combo: comboFor(b),
                comboParts: partsFor(b),
                description: action,
                dispatcher: String(b.dispatcher || ""),
                arg: String(b.arg || ""),
                category: categoryFor(b),
                submap: String(b.submap || "")
            }
            out.push(entry)
        }
        out.sort(function (a, b) {
            var c = a.category.localeCompare(b.category)
            if (c !== 0)
                return c
            return a.description.localeCompare(b.description)
        })
        binds = out
    }

    function refresh() {
        loadFailed = false
        if (!bindsProc.running)
            bindsProc.running = true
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
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-cheatsheet"

    onIsOpenChanged: {
        if (isOpen) {
            query = ""
            searchInput.text = ""
            refresh()
            Qt.callLater(function () {
                if (root.isOpen)
                    searchInput.forceActiveFocus()
            })
        }
    }

    Process {
        id: bindsProc
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parseBinds(this.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.loadFailed = true
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.c.colScrim50

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeOverlay()
        }

        Rectangle {
            id: card
            width: Math.min(900, parent.width - Tokens.gapHuge * 4)
            height: Math.min(parent.height - Tokens.gapHuge * 4, 660)
            anchors.centerIn: parent
            radius: Tokens.radiusVeryLarge
            color: Theme.c.colLayer0NoBlur
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.gapHuge
                spacing: Tokens.gapMedium

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapMedium

                    Icon {
                        name: "keyboard"
                        size: Tokens.iconSizeLarge
                        color: Theme.c.colOnLayer0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Keybind cheatsheet"
                        color: Theme.c.colOnLayer0
                        font.family: Tokens.fontTitle
                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }

                    Text {
                        text: "from hyprctl binds"
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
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
                            text: "Filter by action or key…"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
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
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            onTextEdited: root.query = text
                            Keys.onEscapePressed: ShellState.closeOverlay()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.c.colOutlineVariant
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: sectionsColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: sectionsColumn
                        width: parent.width
                        spacing: Tokens.gapLarge

                        Repeater {
                            model: root.sections

                            delegate: ColumnLayout {
                                id: section
                                required property var modelData

                                Layout.fillWidth: true
                                spacing: Tokens.gapSmall

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.gapSmall

                                    Text {
                                        text: section.modelData.name
                                        color: Theme.c.colPrimary
                                        font.family: Tokens.fontTitle
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                        font.weight: Tokens.weightTitle
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        text: "(" + section.modelData.rows.length + ")"
                                        color: Theme.c.colSubtext
                                        font.family: Tokens.fontNumbers
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                        textFormat: Text.PlainText
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                Repeater {
                                    model: section.modelData.rows

                                    delegate: Rectangle {
                                        id: bindRow
                                        required property var modelData

                                        Layout.fillWidth: true
                                        implicitHeight: rowLayout.implicitHeight + Tokens.gapSmall * 2
                                        radius: Tokens.radiusSmall
                                        color: "transparent"

                                        RowLayout {
                                            id: rowLayout
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: Tokens.gapSmall
                                            anchors.rightMargin: Tokens.gapSmall
                                            spacing: Tokens.gapMedium

                                            Row {
                                                Layout.preferredWidth: Math.max(130,
                                                    keyRow.implicitWidth + Tokens.gapMedium * 2)
                                                Layout.minimumHeight: 28
                                                spacing: Tokens.gapTiny * 2

                                                Row {
                                                    id: keyRow
                                                    anchors.centerIn: parent
                                                    spacing: Tokens.gapTiny * 2

                                                    Repeater {
                                                        model: ShellSettings.cheatsheetSplitButtons
                                                            ? bindRow.modelData.comboParts
                                                            : [bindRow.modelData.comboParts.join(" ")]

                                                        delegate: Row {
                                                            id: keyPart
                                                            required property var modelData
                                                            required property int index
                                                            readonly property var parts: ShellSettings.cheatsheetSplitButtons
                                                                ? bindRow.modelData.comboParts
                                                                : [bindRow.modelData.comboParts.join(" ")]

                                                            spacing: Tokens.gapTiny * 2

                                                            Rectangle {
                                                                implicitWidth: Math.max(28, keyText.implicitWidth + Tokens.gapMedium * 2)
                                                                implicitHeight: 28
                                                                radius: Tokens.radiusVerySmall
                                                                color: Theme.c.colLayer1
                                                                border.width: 1
                                                                border.color: Theme.c.colLayer1Border

                                                                Text {
                                                                    id: keyText
                                                                    anchors.centerIn: parent
                                                                    text: keyPart.modelData
                                                                    color: Theme.c.colOnLayer1
                                                                    font.family: Tokens.fontNerd
                                                                    font.pixelSize: Theme.fs(ShellSettings.cheatsheetKeyFontSize)
                                                                    font.weight: Tokens.weightBody
                                                                    textFormat: Text.PlainText
                                                                }
                                                            }

                                                            Text {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                visible: ShellSettings.cheatsheetSplitButtons
                                                                    && keyPart.index < keyPart.parts.length - 1
                                                                text: "+"
                                                                color: Theme.c.colSubtext
                                                                font.family: Tokens.fontNerd
                                                                font.pixelSize: Theme.fs(ShellSettings.cheatsheetKeyFontSize)
                                                                textFormat: Text.PlainText
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: bindRow.modelData.description
                                                elide: Text.ElideRight
                                                color: Theme.c.colOnLayer0
                                                font.family: Tokens.fontMain
                                                font.pixelSize: Theme.fs(ShellSettings.cheatsheetCommentFontSize)
                                                font.weight: Tokens.weightBody
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            visible: root.totalRows === 0
                            text: root.loadFailed
                                ? "Could not read keybindings from Hyprland (hyprctl binds -j)"
                                : (root.query.trim() === "" ? "No keybindings reported" : "No keybinding matches")
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
