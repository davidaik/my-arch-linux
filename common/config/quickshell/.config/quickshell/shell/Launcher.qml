import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// App launcher (LAUNCH-1…5, SHELL-2): centred overlay on the active monitor,
// opened by Super+Space through the shell IPC, closes on Esc, click outside or
// after launching. Search field focused on open; fuzzy-filters installed
// applications (DesktopEntries — NoDisplay/Hidden already excluded); empty
// query lists alphabetically; Up/Down select, Enter or click launches; Terminal
// applications start in foot (LAUNCH-4); applications only (LAUNCH-5).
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

    property string query: ""
    property int selectedIndex: 0

    readonly property var apps: {
        var list = DesktopEntries.applications.values.slice()
        list.sort(function (a, b) {
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return list
    }

    readonly property var filtered: {
        var q = String(query || "").trim().toLowerCase()
        if (q === "")
            return apps
        var scored = []
        for (var i = 0; i < apps.length; i++) {
            var app = apps[i]
            var name = String(app.name || "")
            var generic = String(app.genericName || "")
            var comment = String(app.comment || "")
            var keywords = app.keywords && app.keywords.length > 0 ? app.keywords.join(" ") : ""
            var score = Math.max(
                fuzzyScore(name, q),
                fuzzyScore(generic, q) * 0.8,
                fuzzyScore(keywords, q) * 0.6,
                fuzzyScore(comment, q) * 0.5
            )
            if (score > 0)
                scored.push({ app: app, score: score })
        }
        scored.sort(function (a, b) {
            if (b.score !== a.score)
                return b.score - a.score
            return String(a.app.name || "").toLowerCase().localeCompare(String(b.app.name || "").toLowerCase())
        })
        var out = []
        for (var j = 0; j < scored.length; j++)
            out.push(scored[j].app)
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

    function moveSelection(delta) {
        if (filtered.length === 0)
            return
        selectedIndex = ((selectedIndex + delta) % filtered.length + filtered.length) % filtered.length
        list.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    function reset() {
        query = ""
        selectedIndex = 0
        searchInput.text = ""
        Qt.callLater(function () {
            if (root.isOpen)
                searchInput.forceActiveFocus()
        })
    }

    onIsOpenChanged: {
        if (isOpen)
            reset()
    }
    Component.onCompleted: if (isOpen) reset()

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
                            text: "Search applications…"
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
                                if (root.filtered.length > 0)
                                    root.launch(root.filtered[root.selectedIndex])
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
                    Layout.preferredHeight: Math.min(Math.max(1, root.filtered.length) * 50, 300)
                    visible: root.filtered.length > 0
                    clip: true
                    spacing: 2
                    model: root.filtered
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
                                    source: rowItem.modelData.icon
                                        ? Quickshell.iconPath(rowItem.modelData.icon, true) : ""
                                    visible: source !== ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    visible: !rowItem.modelData.icon
                                        || Quickshell.iconPath(rowItem.modelData.icon, true) === ""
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
                                root.launch(rowItem.modelData)
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.filtered.length === 0
                    text: root.query.trim() === "" ? "No applications found" : "No matching applications"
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
