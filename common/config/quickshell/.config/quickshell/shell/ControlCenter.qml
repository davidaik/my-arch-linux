import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Control center body (CC-1…6, BAR-11/13, POWER-2, MEDIA-4, Phase 7, D-126).
// Hosted by PanelHost under the bar button (CC-1, SHELL-2):
//   CC-2  quick toggles: Wi-Fi, Bluetooth, Do Not Disturb, dark/light theme,
//         wallpaper selector entry, power profile selector
//   CC-3  volume, microphone and brightness sliders with mute
//   CC-4  battery details (percentage, state, time to empty/full, charge limit)
//   CC-5  recent notifications with Clear all (same data as the history panel)
//   CC-6  session actions — lock, logout, suspend, reboot, shutdown; logout,
//         reboot and shutdown ask for confirmation (D-41)
//   MEDIA-4 media controls card (D-35)
Item {
    id: root

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinkAudio: sink && sink.audio ? sink.audio : null
    readonly property var sourceAudio: source && source.audio ? source.audio : null
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && (battery.isLaptopBattery
        || battery.type === UPowerDeviceType.Battery)
    // UPowerDevice.percentage is a fraction (0…1) — scale to a percentage
    // (the card showed "1%" for a full battery; D-145).
    readonly property real percentage: hasBattery && battery.ready ? battery.percentage * 100 : -1
    readonly property bool charging: hasBattery
        && (battery.state === UPowerDeviceState.Charging
            || battery.state === UPowerDeviceState.FullyCharged
            || battery.state === UPowerDeviceState.PendingCharge)

    property real outVolume: sinkAudio ? sinkAudio.volume : 0
    property bool outMuted: sinkAudio ? sinkAudio.muted : false
    property real micVolume: sourceAudio ? sourceAudio.volume : 0
    property bool micMuted: sourceAudio ? sourceAudio.muted : false
    property real brightness: 0
    property bool brightnessAvailable: false
    property string chargeLimit: ""
    property string pendingAction: ""

    readonly property real tileWidth: Math.max(84, (width - Tokens.gapMedium * 2) / 3)
    readonly property var recent: ShellState.history.slice(0, 3)

    implicitHeight: col.implicitHeight

    function fmtDuration(seconds) {
        if (!isFinite(seconds) || seconds <= 0)
            return ""
        var total = Math.round(seconds)
        var h = Math.floor(total / 3600)
        var m = Math.round((total % 3600) / 60)
        if (h > 0)
            return h + " h " + m + " min"
        return m + " min"
    }

    function batteryStateText() {
        if (!hasBattery)
            return ""
        var s = battery.state
        if (s === UPowerDeviceState.Charging) return "Charging"
        if (s === UPowerDeviceState.Discharging) return "Discharging"
        if (s === UPowerDeviceState.FullyCharged) return "Fully charged"
        if (s === UPowerDeviceState.PendingCharge) return "Charging soon"
        if (s === UPowerDeviceState.PendingDischarge) return "On battery soon"
        if (s === UPowerDeviceState.Empty) return "Empty"
        return ""
    }

    function batteryTimeText() {
        if (!hasBattery || !battery.ready)
            return ""
        if (charging && battery.timeToFull > 0)
            return fmtDuration(battery.timeToFull) + " until full"
        if (!charging && battery.timeToEmpty > 0)
            return fmtDuration(battery.timeToEmpty) + " remaining"
        return ""
    }

    function syncAudio() {
        if (sinkAudio) {
            outVolume = sinkAudio.volume
            outMuted = sinkAudio.muted
        }
        if (sourceAudio) {
            micVolume = sourceAudio.volume
            micMuted = sourceAudio.muted
        }
    }

    function refreshBrightness() {
        if (!brightnessProc.running)
            brightnessProc.running = true
    }

    function setBrightness(v) {
        brightness = Math.max(0, Math.min(1, v))
        brightnessTimer.restart()
    }

    function confirmQuestion(action) {
        if (action === "logout") return "Log out of the session?"
        if (action === "reboot") return "Reboot the computer?"
        if (action === "shutdown") return "Shut down the computer?"
        return ""
    }

    function askAction(action) {
        if (action === "logout" || action === "reboot" || action === "shutdown") {
            pendingAction = action
            return
        }
        runAction(action)
    }

    // Entry points for the dedicated panels (BAR-7…10/12, D-170): with the
    // dots-style bar these are no longer separate bar buttons, so the control
    // center opens them with the same anchor (only one panel is open at a time,
    // SHELL-2).
    function openPanelFromCenter(name) {
        ShellState.togglePanel(name, ShellState.panelScreen, ShellState.panelAnchorX)
    }

    function runAction(action) {
        pendingAction = ""
        if (action === "lock") {
            // IDLE-3, Phase 9 (D-165): detached so the command survives this
            // panel closing. ShellState.closePanel() unloads the panel body
            // (PanelHost Loader), destroying any Process defined here before
            // it can spawn — that is why an in-panel Process never ran the
            // command (control center Lock/Suspend did nothing before D-165).
            // Same logind path as Super+L and before-sleep (hypridle lock_cmd).
            Quickshell.execDetached(["loginctl", "lock-session"])
            ShellState.closePanel()
            return
        }
        if (action === "logout") {
            if (Hyprland.usingLua)
                Hyprland.dispatch("hl.dsp.exit()")
            else
                Hyprland.dispatch("exit")
            return
        }
        // Same rule as lock: detached, then close the panel (IDLE-5/8, D-165).
        if (action === "reboot")
            Quickshell.execDetached(["systemctl", "reboot"])
        else if (action === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"])
        else
            Quickshell.execDetached(["systemctl", "suspend"])
        ShellState.closePanel()
    }

    Component.onCompleted: {
        syncAudio()
        refreshBrightness()
        chargeProc.running = true
    }

    Connections {
        target: root
        function onSinkAudioChanged() { root.syncAudio() }
        function onSourceAudioChanged() { root.syncAudio() }
    }

    Connections {
        target: root.sinkAudio
        function onVolumeChanged() {
            if (root.sinkAudio)
                root.outVolume = root.sinkAudio.volume
        }
        function onMutedChanged() {
            if (root.sinkAudio)
                root.outMuted = root.sinkAudio.muted
        }
    }

    Connections {
        target: root.sourceAudio
        function onVolumeChanged() {
            if (root.sourceAudio)
                root.micVolume = root.sourceAudio.volume
        }
        function onMutedChanged() {
            if (root.sourceAudio)
                root.micMuted = root.sourceAudio.muted
        }
    }

    PwObjectTracker {
        objects: {
            var out = []
            if (root.sink) out.push(root.sink)
            if (root.source) out.push(root.source)
            return out
        }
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
        id: brightnessProc
        command: ["sh", "-c", "brightnessctl -m 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = String(this.text || "").trim()
                var parts = raw.split(",")
                if (parts.length >= 4) {
                    var cur = parseFloat(parts[2])
                    var max = parseFloat(parts[3])
                    if (max > 0) {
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

    Process {
        id: chargeProc
        command: ["sh", "-c", "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do [ -r \"$f\" ] && cat \"$f\" && exit 0; done"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = String(this.text || "").trim()
                if (raw !== "")
                    root.chargeLimit = raw + "%"
            }
        }
    }

    component ToggleTile: Rectangle {
        id: tile
        property string icon: "circle"
        property string label: ""
        property bool checked: false
        property bool available: true
        signal toggled()
        width: root.tileWidth
        height: Tokens.touchTarget + Tokens.gapMedium
        radius: Tokens.radiusSmall
        opacity: available ? 1 : 0.45
        color: checked ? Theme.c.colPrimaryContainer
            : (tileMouse.containsMouse ? Theme.c.colLayer2Hover : Theme.c.colLayer2)
        border.width: checked ? Tokens.borderWidth : 0
        border.color: Theme.c.colPrimary
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Column {
            anchors.centerIn: parent
            spacing: Tokens.gapTiny
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: tile.icon
                size: Tokens.iconSize
                color: tile.checked ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.label
                color: tile.checked ? Theme.c.colOnPrimaryContainer : Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: tile.available
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.toggled()
        }
    }

    component ActionButton: Rectangle {
        id: act
        property string icon: "lock"
        property string label: ""
        signal clicked()
        height: Tokens.touchTarget + Tokens.gapSmall
        radius: Tokens.radiusSmall
        color: actMouse.containsMouse ? Theme.c.colLayer2Hover : Theme.c.colLayer2
        Column {
            anchors.centerIn: parent
            spacing: Tokens.gapTiny
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: act.icon
                size: Tokens.iconSize
                color: Theme.c.colOnLayer1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: act.label
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
        MouseArea {
            id: actMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: act.clicked()
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.gapMedium

        // --- Quick toggles (CC-2) --------------------------------------------
        Flow {
            id: toggles
            Layout.fillWidth: true
            spacing: Tokens.gapMedium

            ToggleTile {
                icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
                label: "Wi-Fi"
                checked: Networking.wifiEnabled
                available: Networking.wifiHardwareEnabled
                onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            ToggleTile {
                icon: root.btAdapter && root.btAdapter.enabled ? "bluetooth" : "bluetooth_disabled"
                label: "Bluetooth"
                checked: root.btAdapter ? root.btAdapter.enabled : false
                available: root.btAdapter !== null
                onToggled: {
                    if (root.btAdapter)
                        root.btAdapter.enabled = !root.btAdapter.enabled
                }
            }
            ToggleTile {
                icon: ShellState.dnd ? "notifications_off" : "notifications"
                label: "Do Not Disturb"
                checked: ShellState.dnd
                onToggled: ShellState.setDnd(!ShellState.dnd)
            }
            ToggleTile {
                icon: Theme.isDark ? "dark_mode" : "light_mode"
                label: Theme.isDark ? "Dark theme" : "Light theme"
                checked: Theme.isDark
                onToggled: ShellState.setDark(!Theme.isDark)
            }
            ToggleTile {
                icon: "wallpaper"
                label: "Wallpaper"
                checked: false
                onToggled: ShellState.openOverlay("wallpaper")
            }
            ToggleTile {
                icon: "settings"
                label: "Settings"
                checked: false
                onToggled: ShellState.openOverlay("settings")
            }
        }

        // --- Panels (BAR-7…10/12, D-170) -------------------------------------
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: "wifi"
                text: "Networks"
                onClicked: root.openPanelFromCenter("wifi")
            }
            ShellButton {
                compact: true
                icon: "bluetooth"
                text: "Devices"
                onClicked: root.openPanelFromCenter("bluetooth")
            }
            ShellButton {
                compact: true
                icon: "volume_up"
                text: "Audio"
                onClicked: root.openPanelFromCenter("audio")
            }
            ShellButton {
                compact: true
                icon: "monitor"
                text: "Displays"
                onClicked: root.openPanelFromCenter("display")
            }
            ShellButton {
                compact: true
                icon: "notifications"
                text: "History"
                onClicked: root.openPanelFromCenter("notifications")
            }
        }

        // --- Power profiles (CC-2, POWER-2) ----------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Text {
                text: "Power profile"
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            Item { Layout.fillWidth: true }

            ShellButton {
                compact: true
                text: "Saver"
                selected: PowerProfiles.profile === PowerProfile.PowerSaver
                onClicked: PowerProfiles.profile = PowerProfile.PowerSaver
            }
            ShellButton {
                compact: true
                text: "Balanced"
                selected: PowerProfiles.profile === PowerProfile.Balanced
                onClicked: PowerProfiles.profile = PowerProfile.Balanced
            }
            ShellButton {
                compact: true
                text: "Performance"
                selected: PowerProfiles.profile === PowerProfile.Performance
                enabled: PowerProfiles.hasPerformanceProfile
                onClicked: PowerProfiles.profile = PowerProfile.Performance
            }
        }

        // --- Sliders (CC-3) --------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: root.outMuted ? "volume_off" : "volume_up"
                selected: root.outMuted
                onClicked: {
                    if (root.sinkAudio) {
                        root.sinkAudio.muted = !root.outMuted
                        root.outMuted = !root.outMuted
                    }
                }
            }
            Slider {
                Layout.fillWidth: true
                enabled: root.sinkAudio !== null
                value: root.outVolume
                onMoved: (v) => {
                    root.outVolume = v
                    if (root.sinkAudio)
                        root.sinkAudio.volume = v
                }
            }
            Text {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.outVolume * 100) + "%"
                color: Theme.c.colSubtext
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ShellButton {
                compact: true
                icon: root.micMuted ? "mic_off" : "mic"
                selected: root.micMuted
                onClicked: {
                    if (root.sourceAudio) {
                        root.sourceAudio.muted = !root.micMuted
                        root.micMuted = !root.micMuted
                    }
                }
            }
            Slider {
                Layout.fillWidth: true
                enabled: root.sourceAudio !== null
                value: root.micVolume
                onMoved: (v) => {
                    root.micVolume = v
                    if (root.sourceAudio)
                        root.sourceAudio.volume = v
                }
            }
            Text {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round(root.micVolume * 100) + "%"
                color: Theme.c.colSubtext
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Icon {
                name: root.brightness < 0.5 ? "brightness_5" : "brightness_7"
                size: Tokens.iconSizeLarge
                color: Theme.c.colOnLayer1
            }
            Slider {
                Layout.fillWidth: true
                enabled: root.brightnessAvailable
                value: root.brightness
                onMoved: (v) => root.setBrightness(v)
            }
            Text {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: root.brightnessAvailable ? Math.round(root.brightness * 100) + "%" : "—"
                color: Theme.c.colSubtext
                font.family: Tokens.fontNumbers
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        // --- Battery details (CC-4) ------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            visible: root.hasBattery
            implicitHeight: batteryCol.implicitHeight + Tokens.gapMedium * 2
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer2Border

            ColumnLayout {
                id: batteryCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.gapMedium
                spacing: Tokens.gapTiny

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall
                    Icon {
                        name: root.charging ? "battery_charging_full" : "battery_5_bar"
                        size: Tokens.iconSize
                        color: root.charging ? Theme.c.colPrimary : Theme.c.colOnLayer1
                    }
                    Text {
                        text: root.percentage >= 0 ? Math.round(root.percentage) + "%" : "—"
                        color: Theme.c.colOnLayer1
                        font.family: Tokens.fontNumbers
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.batteryStateText()
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: root.chargeLimit !== ""
                        text: "Charge limit " + root.chargeLimit
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.batteryTimeText()
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }

        // --- Media card (MEDIA-4) --------------------------------------------
        MediaControls {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.mediaHeight
        }

        // --- Recent notifications (CC-5) -------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            Text {
                Layout.fillWidth: true
                text: "Recent notifications"
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightTitle
                textFormat: Text.PlainText
            }
            ShellButton {
                compact: true
                icon: "delete_sweep"
                text: "Clear all"
                enabled: ShellState.history.length > 0
                onClicked: ShellState.clearHistory()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.recent.length === 0
            text: "No recent notifications"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Repeater {
            model: root.recent
            delegate: RowLayout {
                id: noteRow
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: Tokens.gapSmall

                Text {
                    Layout.fillWidth: true
                    text: (noteRow.modelData.appName !== "" ? noteRow.modelData.appName + ": " : "") + noteRow.modelData.summary
                    elide: Text.ElideRight
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
                Text {
                    text: Qt.formatTime(noteRow.modelData.time, "HH:mm")
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontNumbers
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                    textFormat: Text.PlainText
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.c.colOutlineVariant
        }

        // --- Session actions (CC-6) ------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapSmall

            ActionButton {
                Layout.fillWidth: true
                icon: "lock"
                label: "Lock"
                onClicked: root.askAction("lock")
            }
            ActionButton {
                Layout.fillWidth: true
                icon: "logout"
                label: "Log out"
                onClicked: root.askAction("logout")
            }
            ActionButton {
                Layout.fillWidth: true
                icon: "bedtime"
                label: "Suspend"
                onClicked: root.askAction("suspend")
            }
            ActionButton {
                Layout.fillWidth: true
                icon: "restart_alt"
                label: "Reboot"
                onClicked: root.askAction("reboot")
            }
            ActionButton {
                Layout.fillWidth: true
                icon: "power_settings_new"
                label: "Shut down"
                onClicked: root.askAction("shutdown")
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: root.pendingAction !== ""
            implicitHeight: confirmRow.implicitHeight + Tokens.gapMedium * 2
            radius: Tokens.radiusSmall
            color: Theme.c.colErrorContainer
            border.width: Tokens.borderWidth
            border.color: Theme.c.colError

            RowLayout {
                id: confirmRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.gapMedium
                spacing: Tokens.gapSmall

                Text {
                    Layout.fillWidth: true
                    text: root.confirmQuestion(root.pendingAction)
                    color: Theme.c.colOnErrorContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
                ShellButton {
                    compact: true
                    text: "Cancel"
                    onClicked: root.pendingAction = ""
                }
                ShellButton {
                    compact: true
                    text: "Confirm"
                    primary: true
                    onClicked: root.runAction(root.pendingAction)
                }
            }
        }
    }
}
