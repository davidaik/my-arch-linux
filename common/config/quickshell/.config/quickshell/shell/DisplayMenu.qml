import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Display menu body (DISP-1…5, BAR-9, D-03, D-43, Phase 7, D-130).
// Lists the connected outputs from `hyprctl -j monitors all` (polled every 2 s
// while open so hotplug shows up):
//   DISP-1  outputs with recognisable names (internal panel / external) and
//           enabled state
//   DISP-2  per output: enable/disable (never the last enabled one),
//           resolution + refresh selection (availableModes), scale selection
//   DISP-3  arrangement (left / right / above / below) and mirror mode
//   DISP-4  brightness slider for the internal panel, hidden for others
//   DISP-5  changes apply immediately and are saved in
//           ~/.config/quickshell-state/monitors.json; session-apply.sh
//           re-applies them at login (D-43). A newly seen output without a
//           saved rule keeps the config default rule (external right of the
//           laptop, modules/monitors.lua).
// Changes go through hypr/scripts/session-apply.sh --display (= display-apply.sh
// with `hyprctl eval hl.monitor({...})` on the Lua config, D-95).
Item {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")

    property var monitors: []
    property var overrides: ({})
    property string expandedModeFor: ""
    property string errorText: ""
    property real brightness: 0
    property bool brightnessAvailable: false

    readonly property var scaleChoices: [1, 1.25, 1.5, 2]

    implicitHeight: col.implicitHeight

    // --- Monitor helpers -----------------------------------------------------

    function isInternal(m) {
        var n = String(m.name || "")
        return n.indexOf("eDP") === 0 || n.indexOf("LVDS") === 0 || n.indexOf("DSI") === 0
    }

    function displayName(m) {
        var desc = String(m.description || "")
        if (isInternal(m))
            return String(m.name || "") + " (built-in panel)"
        if (desc !== "")
            return String(m.name || "") + " — " + desc
        return String(m.name || "")
    }

    function saved(name) {
        if (!overrides || !overrides[name])
            return null
        return overrides[name]
    }

    function effEnabled(m) {
        var s = saved(m.name)
        if (s && s.enabled !== undefined)
            return !!s.enabled
        return !m.disabled
    }

    function effMode(m) {
        var s = saved(m.name)
        if (s && typeof s.mode === "string" && s.mode !== "")
            return s.mode
        return "preferred"
    }

    function effPosition(m) {
        var s = saved(m.name)
        if (s && typeof s.position === "string" && s.position !== "")
            return s.position
        return isInternal(m) ? "0x0" : "auto-right"
    }

    function effScale(m) {
        var s = saved(m.name)
        if (s && s.scale !== undefined)
            return Number(s.scale)
        return Number(m.scale || 1)
    }

    function effMirror(m) {
        var s = saved(m.name)
        if (s && typeof s.mirror === "string")
            return s.mirror
        return ""
    }

    function modeLabel(mode) {
        return String(mode).replace(/Hz$/, "")
    }

    function currentModeText(m) {
        var mode = effMode(m)
        if (mode === "preferred")
            return String(m.width) + "×" + String(m.height) + "@"
                + Math.round(Number(m.refreshRate || 0)) + " Hz (preferred)"
        return modeLabel(mode)
    }

    function modeOptions(m) {
        var out = ["preferred"]
        var seen = { preferred: true }
        var modes = m.availableModes && m.availableModes.length > 0
            ? m.availableModes
            : [String(m.width) + "x" + String(m.height) + "@" + Math.round(Number(m.refreshRate || 60))]
        for (var i = 0; i < modes.length; i++) {
            var key = modeLabel(modes[i])
            if (!seen[key]) {
                seen[key] = true
                out.push(key)
            }
        }
        var cur = effMode(m)
        if (cur !== "preferred" && !seen[cur])
            out.push(cur)
        return out
    }

    function scaleOptions(m) {
        var out = scaleChoices.slice()
        var cur = effScale(m)
        if (out.indexOf(cur) < 0)
            out.push(cur)
        return out
    }

    function otherOutputs(m) {
        var out = []
        for (var i = 0; i < monitors.length; i++) {
            var o = monitors[i]
            if (String(o.name || "") !== String(m.name || "") && effEnabled(o))
                out.push(String(o.name || ""))
        }
        return out
    }

    function enabledCount() {
        var n = 0
        for (var i = 0; i < monitors.length; i++) {
            if (effEnabled(monitors[i]))
                n++
        }
        return n
    }

    // --- State write and apply ----------------------------------------------

    function updateOverride(name, patch) {
        var next = {}
        for (var k in overrides)
            next[k] = overrides[k]
        var cur = {}
        if (next[name]) {
            for (var k2 in next[name])
                cur[k2] = next[name][k2]
        }
        for (var p in patch)
            cur[p] = patch[p]
        next[name] = cur
        overrides = next
        monitorsFile.setText(JSON.stringify({ outputs: next }, null, 2) + "\n")
        // Let the FileView write land before the script reads the file.
        applyTimer.restart()
    }

    function toggleEnabled(m, value) {
        errorText = ""
        if (!value && effEnabled(m) && enabledCount() <= 1) {
            errorText = "At least one output must stay enabled"
            return
        }
        updateOverride(m.name, { enabled: !!value })
    }

    function toggleMirror(m, value) {
        if (value) {
            var others = otherOutputs(m)
            updateOverride(m.name, { mirror: others.length > 0 ? others[0] : "eDP-1" })
        } else {
            updateOverride(m.name, { mirror: "" })
        }
    }

    function applyDisplay() {
        errorText = ""
        if (applyProc.running) {
            applyPending = true
            return
        }
        applyProc.command = ["bash", home + "/.config/hypr/scripts/session-apply.sh", "--display"]
        applyProc.running = true
    }

    function refreshMonitors() {
        if (!pollProc.running)
            pollProc.running = true
    }

    function refreshBrightness() {
        if (!brightnessProc.running)
            brightnessProc.running = true
    }

    function setBrightness(v) {
        brightness = Math.max(0, Math.min(1, v))
        brightnessTimer.restart()
    }

    property bool applyPending: false

    Component.onCompleted: {
        refreshMonitors()
        refreshBrightness()
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: root.refreshMonitors()
    }

    Timer {
        id: applyTimer
        interval: 80
        repeat: false
        onTriggered: root.applyDisplay()
    }

    Timer {
        id: brightnessTimer
        interval: 120
        repeat: false
        onTriggered: {
            brightnessSetProc.command = ["sh", "-c", "brightnessctl set " + Math.round(root.brightness * 100) + "% 2>/dev/null"]
            brightnessSetProc.running = true
        }
    }

    Process {
        id: pollProc
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var parsed = null
                try {
                    parsed = JSON.parse(String(this.text || "[]"))
                } catch (e) {
                    parsed = null
                }
                if (Array.isArray(parsed))
                    root.monitors = parsed
            }
        }
    }

    Process {
        id: applyProc
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var msg = String(this.text || "").trim()
                if (msg !== "")
                    root.errorText = msg
            }
        }
        onExited: {
            if (root.applyPending) {
                root.applyPending = false
                root.applyDisplay()
            }
            root.refreshMonitors()
        }
    }

    Process {
        id: brightnessProc
        // Dots Brightness.qml reads brightnessctl g / m (D-176); the -m field
        // order put the percent where max was expected, pinning the slider.
        command: ["sh", "-c", "brightnessctl g 2>/dev/null; brightnessctl m 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var vals = String(this.text || "").trim().split(/\s+/)
                if (vals.length >= 2) {
                    var cur = parseFloat(vals[0])
                    var max = parseFloat(vals[1])
                    if (!isNaN(cur) && max > 0) {
                        root.brightnessAvailable = true
                        root.brightness = Math.max(0, Math.min(1, cur / max))
                    }
                }
            }
        }
    }

    Process {
        id: brightnessSetProc
        // Dots shows the brightness OSD whenever its brightness service
        // changes (quick sliders, D-176): refresh it once the value landed.
        onExited: ShellState.showOsd("brightness")
    }

    FileView {
        id: monitorsFile
        path: root.home + "/.config/quickshell-state/monitors.json"
        preload: true
        printErrors: false
        onLoaded: root.parseOverrides(monitorsFile.text())
        onFileChanged: {
            reload()
            root.parseOverrides(monitorsFile.text())
        }
        watchChanges: true
    }

    function parseOverrides(text) {
        var parsed = null
        try {
            parsed = JSON.parse(String(text || "{}"))
        } catch (e) {
            parsed = null
        }
        if (parsed && typeof parsed === "object" && parsed.outputs && typeof parsed.outputs === "object")
            overrides = parsed.outputs
    }

    // --- UI ------------------------------------------------------------------

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.gapMedium

        Text {
            Layout.fillWidth: true
            visible: root.errorText !== ""
            text: root.errorText
            wrapMode: Text.Wrap
            color: Theme.c.colError
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            Layout.fillWidth: true
            visible: root.monitors.length === 0
            text: "No outputs found"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Repeater {
            model: root.monitors
            delegate: Rectangle {
                id: monCard
                required property var modelData
                required property int index

                Layout.fillWidth: true
                implicitHeight: monCol.implicitHeight + Tokens.gapMedium * 2
                radius: Tokens.radiusSmall
                color: Theme.c.colLayer2
                border.width: Tokens.borderWidth
                border.color: Theme.c.colLayer2Border

                readonly property bool enabledState: root.effEnabled(modelData)
                readonly property bool isInternalOut: root.isInternal(modelData)

                ColumnLayout {
                    id: monCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Tokens.gapMedium
                    spacing: Tokens.gapSmall

                    // DISP-1: output name and enabled switch
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.gapSmall

                        Icon {
                            name: monCard.isInternalOut ? "laptop_mac" : "monitor"
                            size: Tokens.iconSize
                            color: Theme.c.colOnLayer2
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.displayName(monCard.modelData)
                            elide: Text.ElideRight
                            color: Theme.c.colOnLayer2
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightTitle
                            textFormat: Text.PlainText
                        }
                        Switch {
                            checked: monCard.enabledState
                            onToggled: (value) => root.toggleEnabled(monCard.modelData, value)
                        }
                    }

                    // DISP-2: resolution + refresh (availableModes) and scale
                    RowLayout {
                        Layout.fillWidth: true
                        visible: monCard.enabledState
                        spacing: Tokens.gapSmall

                        Text {
                            text: "Mode"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                        Item { Layout.fillWidth: true }
                        ShellButton {
                            compact: true
                            text: root.currentModeText(monCard.modelData)
                            selected: root.expandedModeFor === String(monCard.modelData.name || "")
                            onClicked: root.expandedModeFor = root.expandedModeFor === String(monCard.modelData.name || "")
                                ? "" : String(monCard.modelData.name || "")
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        visible: monCard.enabledState
                            && root.expandedModeFor === String(monCard.modelData.name || "")
                        Layout.preferredHeight: Math.min(modeColumn.implicitHeight, Tokens.listMaxHeight / 2)
                        contentWidth: width
                        contentHeight: modeColumn.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: modeColumn
                            width: parent.width
                            spacing: Tokens.gapTiny

                            Repeater {
                                model: monCard.enabledState ? root.modeOptions(monCard.modelData) : []
                                delegate: MenuRow {
                                    id: modeRow
                                    required property var modelData
                                    required property int index

                                    width: modeColumn.width
                                    title: modeRow.modelData === "preferred"
                                        ? "Preferred (native)"
                                        : String(modeRow.modelData)
                                    selected: root.effMode(monCard.modelData) === modeRow.modelData
                                    onClicked: {
                                        root.updateOverride(monCard.modelData.name, { mode: modeRow.modelData })
                                        root.expandedModeFor = ""
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: monCard.enabledState
                        spacing: Tokens.gapSmall

                        Text {
                            text: "Scale"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: monCard.enabledState ? root.scaleOptions(monCard.modelData) : []
                            delegate: ShellButton {
                                id: scaleChip
                                required property var modelData
                                required property int index
                                compact: true
                                text: String(modelData)
                                selected: root.effScale(monCard.modelData) === Number(modelData)
                                onClicked: root.updateOverride(monCard.modelData.name, { scale: Number(scaleChip.modelData) })
                            }
                        }
                    }

                    // DISP-3: arrangement relative to the other outputs
                    RowLayout {
                        Layout.fillWidth: true
                        visible: monCard.enabledState && root.effMirror(monCard.modelData) === ""
                        spacing: Tokens.gapSmall

                        Text {
                            text: "Position"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: [["Left", "auto-left"], ["Right", "auto-right"], ["Above", "auto-up"], ["Below", "auto-down"]]
                            delegate: ShellButton {
                                id: posChip
                                required property var modelData
                                required property int index
                                compact: true
                                text: String(modelData[0])
                                selected: root.effPosition(monCard.modelData) === modelData[1]
                                onClicked: root.updateOverride(monCard.modelData.name, { position: String(posChip.modelData[1]) })
                            }
                        }
                    }

                    // DISP-3: mirror mode
                    RowLayout {
                        Layout.fillWidth: true
                        visible: monCard.enabledState
                        spacing: Tokens.gapSmall

                        Text {
                            text: "Mirror"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: monCard.enabledState && root.effMirror(monCard.modelData) !== ""
                                ? root.otherOutputs(monCard.modelData) : []
                            delegate: ShellButton {
                                id: mirrorChip
                                required property var modelData
                                required property int index
                                compact: true
                                text: "Mirror of " + String(modelData)
                                selected: root.effMirror(monCard.modelData) === String(modelData)
                                onClicked: root.updateOverride(monCard.modelData.name, { mirror: String(mirrorChip.modelData) })
                            }
                        }
                        Switch {
                            checked: root.effMirror(monCard.modelData) !== ""
                            onToggled: (value) => root.toggleMirror(monCard.modelData, value)
                        }
                    }

                    // DISP-4: brightness for the internal panel only — dots
                    // WindowDialogSlider row (icon + M3 configuration S slider,
                    // percent in the drag tooltip — D-175).
                    RowLayout {
                        Layout.fillWidth: true
                        visible: monCard.enabledState && monCard.isInternalOut
                        spacing: Tokens.gapSmall

                        Icon {
                            name: "light_mode"
                            size: Tokens.fontSizeLarger
                            color: Theme.c.colOnLayer2
                        }
                        Slider {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            configuration: Tokens.sliderConfigS
                            enabled: root.brightnessAvailable
                            value: root.brightness
                            onMoved: (v) => root.setBrightness(v)
                        }
                        Text {
                            visible: !root.brightnessAvailable
                            text: "Unavailable"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
