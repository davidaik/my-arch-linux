import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "DisplayLayout.js" as DisplayLayout

// Display page of the Settings window (DISP-1…5, BAR-9, D-130, D-327): one
// group per output of `hyprctl -j monitors all`, polled every 2 s while the
// page is used so that a plugged or unplugged monitor shows up.
//   DISP-1  outputs with recognisable names (Built-in Display / external)
//   DISP-2  enable/disable (never the last enabled one), resolution + refresh
//           (availableModes), scale
//   DISP-3  arrangement by dragging (DisplayArrangement.qml, D-329) and mirroring
//   DISP-4  brightness, for the built-in panel only
//   DISP-5  changes apply immediately and are saved in
//           ~/.config/quickshell-state/monitors.json; session-apply.sh
//           re-applies them at login (D-43). A new output without a saved rule
//           keeps the default one (right of the laptop, modules/monitors.lua).
// Changes go through hypr/scripts/session-apply.sh --display (= display-apply.sh
// with `hyprctl eval hl.monitor({...})` on the Lua config, D-95).
SettingsPage {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    // Runs hyprctl and brightnessctl only while the page can be seen.
    property bool active: false

    // Both change only when an output really changed: the rows are rebuilt from
    // them, which would close an open dropdown on every poll.
    property var monitors: []
    property var outputNames: []
    property var overrides: ({})
    property real brightness: 0
    property bool brightnessAvailable: false
    property bool applyPending: false
    property bool polled: false

    readonly property var scaleChoices: [1, 1.25, 1.5, 2]
    // Displays with a place of their own: in use and not mirroring another one.
    readonly property var arrangeable: monitors.filter(
        m => !m.disabled && m.mirrorOf === "none" && m.width > 0).map(m => {
        var turned = m.transform % 2 === 1
        return {
            name: m.name, label: shortName(m.name),
            detail: m.width + " × " + m.height,
            x: m.x, y: m.y,
            w: Math.round((turned ? m.height : m.width) / m.scale),
            h: Math.round((turned ? m.width : m.height) / m.scale)
        }
    })
    // A change made here can resize a display or bring one back.
    property bool layoutDirty: false

    signal message(string text, bool isError)

    onActiveChanged: if (active) refresh()

    // --- Output helpers ------------------------------------------------------

    function isInternal(m) {
        var n = String(m.name || "")
        return n.indexOf("eDP") === 0 || n.indexOf("LVDS") === 0 || n.indexOf("DSI") === 0
    }

    function displayName(m) {
        if (isInternal(m))
            return Translation.tr("Built-in Display")
        var name = String(m.name || "")
        var desc = String(m.description || "")
        return desc !== "" ? name + " — " + desc : name
    }

    // For buttons: an external output by its connector only.
    function shortName(name) {
        return isInternal({ name: name }) ? displayName({ name: name }) : name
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
        if (m.disabled)
            return ""
        return Translation.tr("Now") + " " + m.width + " × " + m.height + ", "
            + Math.round(Number(m.refreshRate || 0)) + " Hz"
    }

    function modeOptions(m) {
        var modes = (m.availableModes || []).map(modeLabel)
        var cur = effMode(m)
        if (cur !== "preferred")
            modes.push(cur)
        modes = modes.filter((mode, i) => modes.indexOf(mode) === i)
        return [{ value: "preferred", label: Translation.tr("Preferred (native)") }].concat(
            modes.map(mode => ({ value: mode,
                label: mode.replace("x", " × ").replace("@", ", ") + " Hz" })))
    }

    function scaleOptions(m) {
        var out = scaleChoices.slice()
        var cur = effScale(m)
        if (out.indexOf(cur) < 0)
            out.push(cur)
        return out.map(scale => ({ value: scale, label: Math.round(scale * 100) + "%" }))
    }

    function otherOutputs(m) {
        return monitors.filter(o => o.name !== m.name && effEnabled(o)).map(o => o.name)
    }

    function mirrorOptions(m) {
        var names = otherOutputs(m)
        var cur = effMirror(m)
        if (cur !== "" && names.indexOf(cur) < 0)
            names.push(cur)
        return [{ value: "", label: Translation.tr("Off") }].concat(
            names.map(name => ({ value: name, label: shortName(name) })))
    }

    function enabledCount() {
        var n = 0
        for (var i = 0; i < monitors.length; i++) {
            if (effEnabled(monitors[i]))
                n++
        }
        return n
    }

    function setMonitors(list) {
        var next = list.map(m => ({
            name: String(m.name || ""), description: String(m.description || ""),
            disabled: m.disabled === true, width: m.width, height: m.height,
            refreshRate: m.refreshRate, scale: m.scale, availableModes: m.availableModes,
            x: m.x, y: m.y, transform: Number(m.transform || 0),
            mirrorOf: String(m.mirrorOf || "none")
        }))
        if (JSON.stringify(next) === JSON.stringify(monitors))
            return
        monitors = next
        var names = next.map(m => m.name)
        if (JSON.stringify(names) !== JSON.stringify(outputNames))
            outputNames = names
    }

    // --- State write and apply ----------------------------------------------

    function updateOverride(name, patch) {
        layoutDirty = true
        updateOverrides({ [name]: patch })
    }

    function updateOverrides(patches) {
        var next = Object.assign({}, overrides)
        for (var name in patches)
            next[name] = Object.assign({}, next[name], patches[name])
        overrides = next
        monitorsFile.setText(JSON.stringify({ outputs: next }, null, 2) + "\n")
        // Let the FileView write land before the script reads the file.
        applyTimer.restart()
    }

    // Saves every place, since they only fit together. The laptop stays at 0,0
    // (D-66), so unplugging the others does not move it.
    function savePlaces(places) {
        var internal = places.find(place => isInternal(place))
        var patches = {}
        DisplayLayout.anchored(places, internal ? internal.name : "").forEach(place => {
            var monitor = monitors.find(m => m.name === place.name)
            // The places are only right at this scale.
            patches[place.name] = { position: place.x + "x" + place.y, scale: effScale(monitor) }
        })
        updateOverrides(patches)
    }

    // Saved places do not follow a new resolution or scale by themselves:
    // close the gaps and overlaps it left.
    function settleLayout() {
        if (!layoutDirty || applyTimer.running || applyProc.running)
            return
        layoutDirty = false
        if (arrangeable.length < 2 || !arrangeable.some(
                display => /^-?\d+x-?\d+$/.test(String((saved(display.name) || {}).position || ""))))
            return
        var internal = arrangeable.find(display => isInternal(display))
        var places = DisplayLayout.settle(arrangeable, internal ? internal.name : "")
        if (!DisplayLayout.samePlaces(places, arrangeable))
            savePlaces(places)
    }

    function toggleEnabled(m, value) {
        if (!value && effEnabled(m) && enabledCount() <= 1) {
            message(Translation.tr("At least one output must stay enabled"), true)
            return
        }
        updateOverride(m.name, { enabled: !!value })
    }

    function applyDisplay() {
        if (applyProc.running) {
            applyPending = true
            return
        }
        applyProc.command = ["bash", home + "/.config/hypr/scripts/session-apply.sh", "--display"]
        applyProc.running = true
    }

    function refresh() {
        if (!pollProc.running) {
            pollProc.fresh = !applyTimer.running && !applyProc.running
            pollProc.running = true
        }
        if (!brightnessProc.running && !settingBrightness)
            brightnessProc.running = true
    }

    // The value on screen wins over a poll until it was written.
    readonly property bool settingBrightness: brightnessTimer.running || brightnessSetProc.running

    function setBrightness(v) {
        brightness = Math.max(0, Math.min(1, v))
        brightnessTimer.restart()
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.active
        onTriggered: root.refresh()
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
            // Still writing the previous value: try again after it.
            if (brightnessSetProc.running) {
                restart()
                return
            }
            // The OSD belongs to the shell process (OSD-1, D-176).
            brightnessSetProc.command = ["sh", "-c", "brightnessctl set "
                + Math.round(root.brightness * 100)
                + "% >/dev/null 2>&1; qs -c shell ipc call shell osd brightness >/dev/null 2>&1"]
            brightnessSetProc.running = true
        }
    }

    Process {
        id: pollProc
        // Started after the last change was applied.
        property bool fresh: false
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
                if (Array.isArray(parsed)) {
                    root.setMonitors(parsed)
                    if (pollProc.fresh)
                        root.settleLayout()
                }
                root.polled = true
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
                    root.message(msg, true)
            }
        }
        onExited: {
            if (root.applyPending) {
                root.applyPending = false
                root.applyDisplay()
            }
            root.refresh()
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
                    if (!isNaN(cur) && max > 0 && !root.settingBrightness) {
                        root.brightnessAvailable = true
                        root.brightness = Math.max(0, Math.min(1, cur / max))
                    }
                }
            }
        }
    }

    Process {
        id: brightnessSetProc
    }

    FileView {
        id: monitorsFile
        path: root.home + "/.config/quickshell-state/monitors.json"
        preload: true
        printErrors: false
        onLoaded: root.parseOverrides(monitorsFile.text())
        // Let onLoaded apply the reloaded text (D-194).
        onFileChanged: reload()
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

    // --- Rows ----------------------------------------------------------------

    SettingsGroup {
        available: root.polled && root.outputNames.length === 0

        SettingsRow {
            icon: "desktop_access_disabled"
            text: Translation.tr("No displays found")
            searchable: false
        }
    }

    SettingsGroup {
        title: Translation.tr("Arrangement")
        available: root.arrangeable.length > 1
        unavailableText: Translation.tr("Needs a second display")

        SettingsRow {
            icon: "open_with"
            text: Translation.tr("Position")
            description: Translation.tr("Drag the displays to where they stand")
            keywords: Translation.tr("Arrangement")

            below: DisplayArrangement {
                visible: root.arrangeable.length > 1
                Layout.fillWidth: true
                displays: root.arrangeable
                onArranged: (places) => root.savePlaces(places)
            }
        }
    }

    Repeater {
        model: root.outputNames

        delegate: SettingsGroup {
            id: output

            required property string modelData
            // Empty for a moment while an unplugged output is removed.
            readonly property var monitor: root.monitors.find(m => m.name === modelData)
                || ({ name: modelData, disabled: true })
            readonly property bool enabledState: root.effEnabled(monitor)
            readonly property bool isInternalOut: root.isInternal(monitor)
            readonly property bool hasOthers: root.otherOutputs(monitor).length > 0
            readonly property string mirror: root.effMirror(monitor)

            // No heading when the built-in display is the only one; a search
            // result still needs it for its link.
            title: isInternalOut && root.outputNames.length === 1 && !root.searching
                ? "" : root.displayName(monitor)

            SettingsSwitchRow {
                icon: output.isInternalOut ? "laptop_mac" : "monitor"
                text: Translation.tr("Use this display")
                // Turning off the only one in use would leave a blank laptop.
                description: available ? "" : Translation.tr("The only display in use cannot be turned off")
                available: !output.enabledState || output.hasOthers
                checked: output.enabledState
                onToggled: (value) => root.toggleEnabled(output.monitor, value)
            }
            SettingsSliderRow {
                visible: shown && output.isInternalOut
                searchable: output.isInternalOut
                icon: "light_mode"
                text: Translation.tr("Brightness")
                available: output.enabledState && root.brightnessAvailable
                value: root.brightness * 100
                from: 1
                to: 100
                unit: "%"
                onMoved: (value) => root.setBrightness(value / 100)
            }
            SettingsSelectRow {
                icon: "aspect_ratio"
                text: Translation.tr("Resolution")
                keywords: Translation.tr("Refresh rate")
                description: root.currentModeText(output.monitor)
                available: output.enabledState
                options: root.modeOptions(output.monitor)
                value: root.effMode(output.monitor)
                onSelected: (value) => root.updateOverride(output.modelData, { mode: value })
            }
            SettingsChoiceRow {
                icon: "zoom_in"
                text: Translation.tr("Scale")
                available: output.enabledState
                options: root.scaleOptions(output.monitor)
                currentValue: root.effScale(output.monitor)
                onSelected: (value) => root.updateOverride(output.modelData, { scale: value })
            }
            SettingsChoiceRow {
                icon: "screen_share"
                text: Translation.tr("Mirror")
                description: !output.hasOthers ? Translation.tr("Needs a second display")
                    : Translation.tr("Shows the same picture as another display")
                // Stays usable to turn mirroring off after the other one is gone.
                available: output.enabledState && (output.hasOthers || output.mirror !== "")
                options: root.mirrorOptions(output.monitor)
                currentValue: output.mirror
                onSelected: (value) => root.updateOverride(output.modelData, { mirror: value })
            }
        }
    }
}
