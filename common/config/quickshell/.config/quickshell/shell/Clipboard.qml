import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Clipboard history UI (CLIP-1…4, SESSION-8, D-28, D-116): opened by Super+V
// (or the shell IPC); visual overlay with thumbnail/text preview; selecting
// an entry copies it back to the clipboard; entries can be deleted individually
// or all cleared; typing filters the history; history persists across sessions
// through cliphist's database (~/.cache/cliphist/db), recorded by the
// wl-paste --watch cliphist store watchers started in Hyprland's autostart.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "clipboard"

    property string query: ""
    property var entries: []
    property int selectedIndex: 0
    property bool loadFailed: false

    readonly property var filtered: {
        var q = String(query || "").trim().toLowerCase()
        if (q === "")
            return entries
        var out = []
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i]
            if (String(e.preview || "").toLowerCase().indexOf(q) >= 0
                || String(e.id) === q)
                out.push(e)
        }
        return out
    }

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    function parseList(text) {
        var lines = String(text || "").split("\n")
        var out = []
        for (var i = 0; i < lines.length && out.length < 100; i++) {
            var line = lines[i]
            if (line === "")
                continue
            var tab = line.indexOf("\t")
            var id = tab >= 0 ? line.substring(0, tab) : line
            if (!/^[0-9]+$/.test(id))
                continue
            var preview = tab >= 0 ? line.substring(tab + 1) : ""
            var isImage = preview.indexOf("[[ binary") === 0
                || preview.indexOf("binary data") >= 0
                || /image\//.test(preview)
            out.push({
                id: id,
                raw: line,
                preview: isImage ? "Image" : preview,
                isImage: isImage
            })
        }
        entries = out
        if (selectedIndex >= out.length)
            selectedIndex = Math.max(0, out.length - 1)
    }

    function refresh() {
        loadFailed = false
        if (!listProc.running)
            listProc.running = true
    }

    function copyEntry(entry) {
        if (!entry || !/^[0-9]+$/.test(String(entry.id)))
            return
        copyProc.command = ["sh", "-c", "cliphist decode " + entry.id + " | wl-copy"]
        copyProc.running = true
        ShellState.closeOverlay()
    }

    function deleteEntry(entry) {
        if (!entry)
            return
        if (deleteProc.running)
            return
        // stdin stays enabled until onStarted writes the line and closes it
        // (cliphist delete reads stdin to EOF — D-123).
        deleteProc.stdinEnabled = true
        deleteProc.pendingLine = entry.raw
        deleteProc.running = true
    }

    function wipeAll() {
        wipeProc.running = true
    }

    function moveSelection(delta) {
        if (filtered.length === 0)
            return
        selectedIndex = ((selectedIndex + delta) % filtered.length + filtered.length) % filtered.length
        clipList.positionViewAtIndex(selectedIndex, ListView.Contain)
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
    WlrLayershell.namespace: "quickshell-clipboard"

    onIsOpenChanged: {
        if (isOpen) {
            query = ""
            searchInput.text = ""
            selectedIndex = 0
            refresh()
            Qt.callLater(function () {
                if (root.isOpen)
                    searchInput.forceActiveFocus()
            })
        }
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parseList(this.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.loadFailed = true
        }
    }

    Process {
        id: copyProc
        command: ["sh", "-c", "cliphist decode 0 | wl-copy"]
    }

    Process {
        id: wipeProc
        command: ["cliphist", "wipe"]
        onExited: root.refresh()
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
            // (io.ReadAll); leaving the write channel open blocks it forever.
            // Closing stdin here lets the process finish and exit (D-123).
            stdinEnabled = false
        }
        onExited: root.refresh()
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
            width: Math.min(760, parent.width - Tokens.gapHuge * 3)
            height: Math.min(parent.height - Tokens.gapHuge * 3, 620)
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
                        name: "content_paste"
                        size: Tokens.iconSizeLarge
                        color: Theme.c.colOnLayer0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Clipboard history"
                        color: Theme.c.colOnLayer0
                        font.family: Tokens.fontTitle
                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }

                    ShellButton {
                        compact: true
                        icon: "delete_sweep"
                        text: "Clear all"
                        enabled: root.entries.length > 0
                        onClicked: root.wipeAll()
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
                            text: "Filter clipboard history…"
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
                            onTextEdited: {
                                root.query = text
                                root.selectedIndex = 0
                            }
                            onAccepted: {
                                if (root.filtered.length > 0)
                                    root.copyEntry(root.filtered[root.selectedIndex])
                            }
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onEscapePressed: ShellState.closeOverlay()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.c.colOutlineVariant
                }

                ListView {
                    id: clipList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: root.filtered
                    currentIndex: root.selectedIndex

                    delegate: Rectangle {
                        id: clipRow
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.selectedIndex
                        readonly property string thumbPath: Quickshell.cachePath("cliphist-" + modelData.id + ".png")

                        width: clipList.width
                        height: Math.max(Tokens.touchTarget, rowContent.implicitHeight + Tokens.gapMedium * 2)
                        radius: Tokens.radiusSmall
                        color: selected
                            ? Theme.c.colLayer2
                            : (rowMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Theme.c.colPrimary

                        // Thumbnail decoding for image entries (CLIP-1)
                        Process {
                            id: thumbProc
                            command: ["sh", "-c", "f=" + root.shellQuote(clipRow.thumbPath)
                                + "; mkdir -p \"$(dirname \"$f\")\"; cliphist decode "
                                + clipRow.modelData.id + " > \"$f\""]
                            onExited: (exitCode, exitStatus) => {
                                if (exitCode === 0) {
                                    thumbImage.source = ""
                                    thumbImage.source = "file://" + clipRow.thumbPath + "?t=" + Date.now()
                                }
                            }
                        }

                        Component.onCompleted: {
                            if (modelData.isImage)
                                thumbProc.running = true
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedIndex = clipRow.index
                                root.copyEntry(clipRow.modelData)
                            }
                        }

                        RowLayout {
                            id: rowContent
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.gapMedium
                            anchors.rightMargin: Tokens.gapSmall
                            spacing: Tokens.gapMedium

                            // Dots shared CliphistImage (D-219): decodes the
                            // cliphist image entry and scales it into the 64 x
                            // 44 preview cell; text entries keep the notes
                            // symbol.
                            Item {
                                Layout.preferredWidth: 64
                                Layout.preferredHeight: 44

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Tokens.radiusVerySmall
                                    color: Theme.c.colLayer1
                                }

                                CliphistImage {
                                    anchors.centerIn: parent
                                    visible: clipRow.modelData.isImage
                                    entry: clipRow.modelData.raw
                                    maxWidth: 64
                                    maxHeight: 44
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: !clipRow.modelData.isImage
                                    text: "notes"
                                    iconSize: Tokens.iconSizeLarge
                                    color: Theme.c.colSubtext
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: clipRow.modelData.preview
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                                elide: Text.ElideRight
                                color: Theme.c.colOnLayer1
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            }

                            // Individual delete (touch target 44 px)
                            Item {
                                Layout.preferredWidth: Tokens.touchTarget
                                Layout.preferredHeight: Tokens.touchTarget

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 32
                                    height: 32
                                    radius: Tokens.radiusFull
                                    color: delMouse.containsMouse ? Theme.c.colLayer2Hover : "transparent"

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "delete"
                                        size: Tokens.iconSize
                                        color: Theme.c.colSubtext
                                    }
                                }

                                MouseArea {
                                    id: delMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.deleteEntry(clipRow.modelData)
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.filtered.length === 0
                    spacing: Tokens.gapSmall

                    Icon {
                        Layout.alignment: Qt.AlignHCenter
                        name: "content_paste_off"
                        size: 32
                        color: Theme.c.colSubtext
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loadFailed
                            ? "cliphist is not available — install it (common/dependencies/shell.txt)"
                            : (root.query.trim() === "" ? "Clipboard history is empty" : "No clipboard entry matches")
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
}
