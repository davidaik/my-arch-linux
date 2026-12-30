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

// Control center body — dots-hyprland `ii` right-sidebar control center
// (CC-1…6, BAR-7…13, POWER-2, MEDIA-4, D-126, D-170, D-172).
//
// Hosted full-height on the right edge by PanelHost (dots sidebarRight
// geometry: layer 0, 19 px radius, 5 px top/bottom/right margin, 445 px
// surface). Composition follows dots SidebarRightContent:
//   - system row: uptime pill + reload/settings/power circle buttons
//   - quick sliders card: brightness, output volume + mute, mic + mute (CC-3)
//   - quick toggles card: dots Android-style grid — Wi-Fi, Bluetooth, DND,
//     dark/light, audio, wallpaper, Displays, History (CC-2, D-170 entries)
//     and the power-profile selector (CC-2, POWER-2)
//   - notifications card: list + DND/count/Clear all status row (CC-5)
//   - media controls card (MEDIA-4)
//   - battery card: percentage, state, time, charge threshold (CC-4)
//   - collapsible calendar bottom widget (dots BottomWidgetGroup)
//   - session actions card: lock/logout/suspend/reboot/shutdown with inline
//     confirmation (CC-6, IDLE-3/5/8)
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
    property int gamma: 100
    readonly property real brightnessSliderValue: gamma === 100
        ? Tokens.controlBrightnessGammaSplit + brightness * (1 - Tokens.controlBrightnessGammaSplit)
        : (gamma - Tokens.controlGammaLowerLimit)
            / (100 - Tokens.controlGammaLowerLimit)
            * Tokens.controlBrightnessGammaSplit
    readonly property var brightnessStopIndicators:
        gamma !== 100 && brightness !== 0
            ? [Tokens.controlBrightnessGammaSplit
                + brightness * (1 - Tokens.controlBrightnessGammaSplit)] : []
    readonly property string brightnessTooltip: gamma === 100
        ? Math.round(brightness * 100) + "%" : "Gamma " + gamma + "%"
    property string chargeLimit: ""
    property string pendingAction: ""
    property string uptimeText: "0h, 0m"
    property bool sessionOpen: true
    property int tick: 0

    // Notification history (CC-5, same data as the history panel; newest
    // first, capped so the sidebar list stays light).
    readonly property var recent: ShellState.history.slice(0, 30)

    readonly property var wifiDevice: {
        const t = tick
        const devs = Networking.devices.values
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi)
                return devs[i]
        }
        return null
    }
    readonly property var wifiNetworks: {
        const t = tick
        const d = root.wifiDevice
        return d ? d.networks.values.slice() : []
    }
    readonly property var currentWifi: {
        const t = tick
        const list = root.wifiNetworks
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected)
                return list[i]
        }
        return null
    }
    readonly property var btConnected: {
        const t = tick
        const a = root.btAdapter
        if (!a)
            return null
        const list = a.devices.values
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected)
                return list[i]
        }
        return null
    }

    implicitHeight: col.implicitHeight

    function wifiStatusText() {
        if (!Networking.wifiHardwareEnabled)
            return "Unavailable"
        if (!Networking.wifiEnabled)
            return "Off"
        return root.currentWifi ? String(root.currentWifi.name) : "On"
    }

    function btDeviceName(d) {
        if (!d)
            return ""
        let n = String(d.name || "")
        if (n === "")
            n = String(d.deviceName || "")
        if (n === "")
            n = String(d.address || "")
        return n
    }

    function bluetoothStatusText() {
        if (!root.btAdapter)
            return "Unavailable"
        if (!root.btAdapter.enabled)
            return "Off"
        return root.btConnected ? root.btDeviceName(root.btConnected) : "On"
    }

    function updateUptime(text) {
        const seconds = Number(String(text || "").trim().split(/\s+/)[0] || 0)
        if (!isFinite(seconds))
            return
        const days = Math.floor(seconds / 86400)
        const hours = Math.floor((seconds % 86400) / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        let formatted = ""
        if (days > 0)
            formatted += days + "d"
        if (hours > 0)
            formatted += (formatted ? ", " : "") + hours + "h"
        if (minutes > 0 || !formatted)
            formatted += (formatted ? ", " : "") + minutes + "m"
        root.uptimeText = formatted
    }

    function fmtDuration(seconds) {
        if (!isFinite(seconds) || seconds <= 0)
            return ""
        const total = Math.round(seconds)
        const h = Math.floor(total / 3600)
        const m = Math.round((total % 3600) / 60)
        if (h > 0)
            return h + " h " + m + " min"
        return m + " min"
    }

    function batteryStateText() {
        if (!hasBattery)
            return ""
        const s = battery.state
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

    function setGamma(g) {
        gamma = Math.max(Tokens.controlGammaLowerLimit,
            Math.min(100, Math.round(g)))
        gammaTimer.restart()
    }

    // Dots QuickSliders brightness/gamma split (D-175): the lower 30 % of the
    // track is hyprsunset gamma (25…100), the upper 70 % is the backlight.
    function setBrightnessSlider(v) {
        const split = Tokens.controlBrightnessGammaSplit
        if (v >= split) {
            setBrightness((v - split) / (1 - split))
            if (gamma !== 100)
                setGamma(100)
        } else {
            if (brightness !== 0)
                setBrightness(0)
            setGamma(v / split * (100 - Tokens.controlGammaLowerLimit)
                + Tokens.controlGammaLowerLimit)
        }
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

    // Entry points for the dedicated panels (BAR-7…10/12, D-170): the Wi-Fi,
    // Bluetooth and Audio toggles open their panel from the text area and the
    // Displays / History toggles open theirs directly; only one panel is open
    // at a time (SHELL-2).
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
            const out = []
            if (root.sink) out.push(root.sink)
            if (root.source) out.push(root.source)
            return out
        }
    }

    // Uptime pill (dots DateTime.uptime: "1d, 2h, 15m").
    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: uptimeFile.reload()
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        preload: true
        printErrors: false
        onLoaded: root.updateUptime(uptimeFile.text())
    }

    // Live Wi-Fi / Bluetooth status refresh (SHELL-4).
    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: root.tick = root.tick + 1
    }

    Timer {
        id: brightnessTimer
        interval: 120
        repeat: false
        onTriggered: {
            // Never black the panel completely (dots syncBrightness): 0 % maps
            // to 1 %, then gamma dims further in the lower 30 % zone.
            const pct = Math.max(1, Math.round(root.brightness * 100))
            brightnessSetProc.command = ["sh", "-c", "brightnessctl set " + pct + "% --quiet 2>/dev/null"]
            brightnessSetProc.running = true
        }
    }

    Timer {
        id: gammaTimer
        interval: 120
        repeat: false
        onTriggered: {
            // Dots Hyprsunset service: make sure the daemon runs, then set
            // gamma through Hyprland's hyprsunset IPC (retry until the
            // hyprsunset socket is ready — dots races the startup too).
            gammaSetProc.command = ["bash", "-c",
                "pidof hyprsunset >/dev/null 2>&1 || (hyprsunset >/dev/null 2>&1 &); "
                + "for i in 1 2 3 4 5 6 7 8 9 10; do "
                + "hyprctl hyprsunset gamma " + root.gamma + " 2>/dev/null && exit 0; "
                + "sleep 0.1; done; exit 0"]
            gammaSetProc.running = true
        }
    }

    Process {
        id: gammaSetProc
    }

    Process {
        id: brightnessProc
        // Dots Brightness.qml reads brightnessctl g / m (D-176); the -m field
        // order put the percent where max was expected, pinning the slider.
        command: ["sh", "-c", "brightnessctl g 2>/dev/null; brightnessctl m 2>/dev/null"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const vals = String(this.text || "").trim().split(/\s+/)
                if (vals.length >= 2) {
                    const cur = parseFloat(vals[0])
                    const max = parseFloat(vals[1])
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

    Process {
        id: chargeProc
        command: ["sh", "-c", "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do [ -r \"$f\" ] && cat \"$f\" && exit 0; done"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const raw = String(this.text || "").trim()
                if (raw !== "")
                    root.chargeLimit = raw + "%"
            }
        }
    }

    // --- Local components ---------------------------------------------------

    component CircleButton: Rectangle {
        id: button
        property string icon: "circle"
        property bool toggled: false
        signal clicked()
        width: Tokens.controlSystemButtonSize
        height: Tokens.controlSystemButtonSize
        radius: Tokens.controlSystemButtonRadius
        color: {
            if (button.toggled) {
                if (buttonMouse.pressed) return Theme.c.colPrimaryActive
                if (buttonMouse.containsMouse) return Theme.c.colPrimaryHover
                return Theme.c.colPrimary
            }
            if (buttonMouse.pressed) return Theme.c.colLayer1Active
            if (buttonMouse.containsMouse) return Theme.c.colLayer1Hover
            return "transparent"
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Icon {
            anchors.centerIn: parent
            name: button.icon
            size: Tokens.controlSystemIconSize
            fill: button.toggled ? 1 : 0
            color: button.toggled ? Theme.c.colOnPrimary : Theme.c.colOnLayer1
        }
        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    component ProfileButton: Rectangle {
        id: profileButton
        property string icon: "circle"
        property string label: ""
        property bool selected: false
        signal clicked()
        implicitHeight: Tokens.controlNotificationStatusHeight
        radius: Tokens.radiusFull
        opacity: enabled ? 1 : 0.45
        color: {
            if (profileButton.selected) {
                if (profileMouse.pressed) return Theme.c.colPrimaryActive
                if (profileMouse.containsMouse) return Theme.c.colPrimaryHover
                return Theme.c.colPrimary
            }
            if (profileMouse.pressed) return Theme.c.colLayer2Active
            if (profileMouse.containsMouse) return Theme.c.colLayer2Hover
            return Theme.c.colLayer2
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        RowLayout {
            anchors.centerIn: parent
            spacing: Tokens.gapSmall
            Icon {
                name: profileButton.icon
                size: Tokens.fontSizeLarger
                fill: profileButton.selected ? 1 : 0
                color: profileButton.selected ? Theme.c.colOnPrimary
                    : Theme.c.colOnLayer2
            }
            Text {
                text: profileButton.label
                color: profileButton.selected ? Theme.c.colOnPrimary
                    : Theme.c.colOnLayer2
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
        MouseArea {
            id: profileMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: profileButton.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: profileButton.clicked()
        }
    }

    component StatusButton: Rectangle {
        id: statusButton
        property string icon: ""
        property string text: ""
        property bool toggled: false
        property bool interactive: true
        signal clicked()
        implicitHeight: Tokens.controlNotificationStatusHeight
        implicitWidth: statusButtonRow.implicitWidth + Tokens.gapHuge * 2
        radius: Tokens.controlNotificationStatusRadius
        color: {
            if (statusButton.toggled) {
                if (statusMouse.pressed) return Theme.c.colPrimaryActive
                if (statusMouse.containsMouse) return Theme.c.colPrimaryHover
                return Theme.c.colPrimary
            }
            if (statusMouse.pressed) return Theme.c.colLayer2Active
            if (statusMouse.containsMouse) return Theme.c.colLayer2Hover
            return Theme.c.colLayer2
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        RowLayout {
            id: statusButtonRow
            anchors.centerIn: parent
            spacing: Tokens.gapSmall
            Icon {
                visible: statusButton.icon !== ""
                name: statusButton.icon
                size: Tokens.controlNotificationIconSize
                fill: statusButton.toggled ? 1 : 0
                color: statusButton.toggled ? Theme.c.colOnPrimary
                    : Theme.c.colOnLayer1
            }
            Text {
                visible: statusButton.text !== ""
                text: statusButton.text
                color: statusButton.toggled ? Theme.c.colOnPrimary
                    : Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
        MouseArea {
            id: statusMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: statusButton.interactive
            cursorShape: statusButton.interactive
                ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: statusButton.clicked()
        }
    }

    component ActionButton: Rectangle {
        id: act
        property string icon: "lock"
        property string label: ""
        signal clicked()
        implicitHeight: Tokens.controlSessionButtonHeight
        radius: Tokens.radiusNormal
        color: {
            if (actMouse.pressed) return Theme.c.colLayer2Active
            if (actMouse.containsMouse) return Theme.c.colLayer2Hover
            return Theme.c.colLayer2
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Column {
            anchors.centerIn: parent
            spacing: Tokens.gapTiny
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: act.icon
                size: Tokens.iconSize
                color: Theme.c.colOnLayer2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, act.width - Tokens.gapSmall)
                horizontalAlignment: Text.AlignHCenter
                text: act.label
                elide: Text.ElideRight
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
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

    // --- Layout -------------------------------------------------------------

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: Tokens.controlSidebarGap
        spacing: Tokens.controlSidebarGap

        // --- System row: uptime pill + reload/settings/power ----------------
        Item {
            Layout.fillWidth: true
            implicitHeight: Tokens.controlSystemRowHeight

            Rectangle {
                id: uptimePill
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: Tokens.controlSystemRowHeight
                width: uptimeRow.implicitWidth + Tokens.controlUptimePillPadX * 2
                radius: Tokens.radiusFull
                color: Theme.c.colLayer1

                Row {
                    id: uptimeRow
                    anchors.centerIn: parent
                    spacing: Tokens.controlUptimeGap

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "computer"
                        size: Tokens.controlUptimeIconSize
                        color: Theme.c.colOnLayer0
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Up " + root.uptimeText
                        color: Theme.c.colOnLayer0
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: Tokens.controlSystemRowHeight
                width: systemButtons.implicitWidth
                    + Tokens.controlSystemGroupPadding * 2
                radius: Tokens.radiusFull
                color: Theme.c.colLayer1

                Row {
                    id: systemButtons
                    anchors.centerIn: parent
                    spacing: Tokens.controlSystemButtonGap

                    CircleButton {
                        icon: "restart_alt"
                        onClicked: {
                            Quickshell.execDetached(["hyprctl", "reload"])
                            Quickshell.reload(true)
                        }
                    }
                    CircleButton {
                        icon: "settings"
                        onClicked: ShellState.openOverlay("settings")
                    }
                    CircleButton {
                        icon: "power_settings_new"
                        onClicked: root.sessionOpen = !root.sessionOpen
                    }
                }
            }
        }

        // --- Quick sliders (CC-3) --------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: slidersColumn.implicitHeight
                + Tokens.controlSliderPadV * 2
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1

            Column {
                id: slidersColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Tokens.controlSliderPadH
                anchors.rightMargin: Tokens.controlSliderPadH
                anchors.topMargin: Tokens.controlSliderPadV

                QuickSlider {
                    width: parent.width
                    icon: "light_mode"
                    secondaryIcon: "wb_twilight"
                    value: root.brightnessSliderValue
                    enabled: root.brightnessAvailable
                    stopIndicatorValues: root.brightnessStopIndicators
                    tooltipOverride: root.brightnessTooltip
                    onMoved: (v) => root.setBrightnessSlider(v)
                }

                QuickSlider {
                    width: parent.width
                    icon: root.outMuted ? "volume_off" : "volume_up"
                    value: root.outVolume
                    enabled: root.sinkAudio !== null
                    clickableIcon: true
                    onMoved: (v) => {
                        root.outVolume = v
                        if (root.sinkAudio)
                            root.sinkAudio.volume = v
                    }
                    onIconClicked: {
                        if (root.sinkAudio) {
                            root.sinkAudio.muted = !root.outMuted
                            root.outMuted = !root.outMuted
                        }
                    }
                }

                QuickSlider {
                    width: parent.width
                    icon: root.micMuted ? "mic_off" : "mic"
                    value: root.micVolume
                    enabled: root.sourceAudio !== null
                    clickableIcon: true
                    onMoved: (v) => {
                        root.micVolume = v
                        if (root.sourceAudio)
                            root.sourceAudio.volume = v
                    }
                    onIconClicked: {
                        if (root.sourceAudio) {
                            root.sourceAudio.muted = !root.micMuted
                            root.micMuted = !root.micMuted
                        }
                    }
                }
            }
        }

        // --- Quick toggles (CC-2, POWER-2) -----------------------------------
        // Dots AndroidQuickPanel sits directly on the layer-0 sidebar (no
        // card): 6 px padding and 6 px gaps around the toggle grid.
        Item {
            id: togglesCard
            Layout.fillWidth: true
            implicitHeight: togglesColumn.implicitHeight
                + Tokens.controlTogglePadding * 2

            Column {
                id: togglesColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Tokens.controlTogglePadding
                anchors.rightMargin: Tokens.controlTogglePadding
                anchors.topMargin: Tokens.controlTogglePadding
                spacing: Tokens.controlToggleSpacing

                readonly property real cellWidth: Math.max(20,
                    (width - Tokens.controlToggleSpacing
                        * (Tokens.controlToggleColumns - 1))
                    / Tokens.controlToggleColumns)

                Row {
                    width: parent.width
                    spacing: Tokens.controlToggleSpacing

                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 2
                        icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
                        name: "Wi-Fi"
                        status: root.wifiStatusText()
                        toggled: Networking.wifiEnabled
                        available: Networking.wifiHardwareEnabled
                        hasAltAction: true
                        onActivated: Networking.wifiEnabled = !Networking.wifiEnabled
                        onAltActivated: root.openPanelFromCenter("wifi")
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 2
                        icon: root.btConnected ? "bluetooth_connected"
                            : (root.btAdapter && root.btAdapter.enabled
                                ? "bluetooth" : "bluetooth_disabled")
                        name: "Bluetooth"
                        status: root.bluetoothStatusText()
                        toggled: root.btAdapter ? root.btAdapter.enabled : false
                        available: root.btAdapter !== null
                        hasAltAction: true
                        onActivated: {
                            if (root.btAdapter)
                                root.btAdapter.enabled = !root.btAdapter.enabled
                        }
                        onAltActivated: root.openPanelFromCenter("bluetooth")
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 1
                        icon: ShellState.dnd ? "notifications_paused"
                            : "do_not_disturb_on"
                        name: "Do Not Disturb"
                        status: ShellState.dnd ? "On" : "Off"
                        toggled: ShellState.dnd
                        onActivated: ShellState.setDnd(!ShellState.dnd)
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 1
                        icon: "notifications"
                        name: "History"
                        badge: ShellState.unread > 0 && !ShellState.dnd
                        onActivated: root.openPanelFromCenter("notifications")
                    }
                }

                Row {
                    width: parent.width
                    spacing: Tokens.controlToggleSpacing

                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 2
                        icon: "contrast"
                        name: "Dark Mode"
                        status: Theme.isDark ? "Dark" : "Light"
                        toggled: Theme.isDark
                        onActivated: ShellState.setDark(!Theme.isDark)
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 2
                        icon: root.outMuted ? "volume_off" : "volume_up"
                        name: "Audio output"
                        status: root.outMuted ? "Muted" : "Unmuted"
                        toggled: !root.outMuted
                        available: root.sinkAudio !== null
                        hasAltAction: true
                        onActivated: {
                            if (root.sinkAudio) {
                                root.sinkAudio.muted = !root.outMuted
                                root.outMuted = !root.outMuted
                            }
                        }
                        onAltActivated: root.openPanelFromCenter("audio")
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 1
                        icon: "wallpaper"
                        name: "Wallpaper"
                        onActivated: ShellState.openOverlay("wallpaper")
                    }
                    QuickToggle {
                        cellWidth: togglesColumn.cellWidth
                        cellSize: 1
                        icon: "monitor"
                        name: "Displays"
                        onActivated: root.openPanelFromCenter("display")
                    }
                }

                // Power profile selector (CC-2, POWER-2)
                RowLayout {
                    width: parent.width
                    spacing: Tokens.controlToggleSpacing

                    ProfileButton {
                        Layout.fillWidth: true
                        icon: "energy_savings_leaf"
                        label: "Saver"
                        selected: PowerProfiles.profile === PowerProfile.PowerSaver
                        onClicked: PowerProfiles.profile = PowerProfile.PowerSaver
                    }
                    ProfileButton {
                        Layout.fillWidth: true
                        icon: "airwave"
                        label: "Balanced"
                        selected: PowerProfiles.profile === PowerProfile.Balanced
                        onClicked: PowerProfiles.profile = PowerProfile.Balanced
                    }
                    ProfileButton {
                        Layout.fillWidth: true
                        icon: "local_fire_department"
                        label: "Performance"
                        selected: PowerProfiles.profile === PowerProfile.Performance
                        enabled: PowerProfiles.hasPerformanceProfile
                        onClicked: PowerProfiles.profile = PowerProfile.Performance
                    }
                }
            }
        }

        // --- Notifications (CC-5) --------------------------------------------
        Rectangle {
            id: notificationsCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1
            clip: true

            Item {
                anchors.fill: parent
                anchors.margins: Tokens.controlNotificationMargin

                ListView {
                    id: notificationList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: statusRow.top
                    anchors.bottomMargin: Tokens.controlNotificationMargin
                    clip: true
                    spacing: Tokens.gapTiny
                    model: root.recent

                    delegate: Rectangle {
                        id: noteRow
                        required property var modelData
                        required property int index
                        width: notificationList.width
                        height: noteContent.implicitHeight + Tokens.gapSmall * 2
                        radius: Tokens.radiusSmall
                        color: noteMouse.containsMouse ? Theme.c.colLayer1Hover
                            : "transparent"

                        MouseArea {
                            id: noteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton)
                                    ShellState.dismissEntry(noteRow.modelData)
                                else
                                    ShellState.invokeEntry(noteRow.modelData)
                            }
                        }

                        RowLayout {
                            id: noteContent
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Tokens.gapSmall
                            anchors.rightMargin: Tokens.gapTiny
                            spacing: Tokens.gapSmall

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignTop
                                radius: Tokens.radiusVerySmall
                                color: Theme.c.colLayer2

                                Image {
                                    id: noteIcon
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    source: noteRow.modelData.appIcon
                                        ? Quickshell.iconPath(noteRow.modelData.appIcon, true)
                                        : ""
                                    visible: source !== ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                                Icon {
                                    anchors.centerIn: parent
                                    visible: !noteIcon.visible
                                    name: "notifications"
                                    size: Tokens.iconSize
                                    color: Theme.c.colSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.gapTiny

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.gapSmall

                                    Text {
                                        Layout.fillWidth: true
                                        text: noteRow.modelData.appName !== ""
                                            ? noteRow.modelData.appName : "Notification"
                                        elide: Text.ElideRight
                                        color: Theme.c.colSubtext
                                        font.family: Tokens.fontMain
                                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                        font.weight: Tokens.weightTitle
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

                                Text {
                                    Layout.fillWidth: true
                                    text: noteRow.modelData.summary
                                    elide: Text.ElideRight
                                    color: Theme.c.colOnLayer1
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                    font.weight: Tokens.weightTitle
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: noteRow.modelData.body !== ""
                                    text: noteRow.modelData.body
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideRight
                                    color: Theme.c.colSubtext
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                            }

                            Item {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignTop

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 28
                                    height: 28
                                    radius: Tokens.radiusFull
                                    color: dismissMouse.containsMouse
                                        ? Theme.c.colLayer2Hover : "transparent"

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: Tokens.fontSizeNormal
                                        color: Theme.c.colSubtext
                                    }
                                }

                                MouseArea {
                                    id: dismissMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ShellState.dismissEntry(noteRow.modelData)
                                }
                            }
                        }
                    }
                }

                // Empty placeholder (dots PagePlaceholder "Nothing").
                Column {
                    anchors.centerIn: parent
                    visible: root.recent.length === 0
                        && notificationsCard.height > 140
                    spacing: Tokens.gapSmall

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "notifications_active"
                        size: 48
                        color: Theme.c.colOutlineVariant
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Nothing"
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }

                RowLayout {
                    id: statusRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: Tokens.gapSmall

                    StatusButton {
                        icon: "notifications_paused"
                        toggled: ShellState.dnd
                        onClicked: ShellState.setDnd(!ShellState.dnd)
                    }
                    StatusButton {
                        Layout.fillWidth: true
                        text: ShellState.history.length
                            + (ShellState.history.length === 1
                                ? " notification" : " notifications")
                        interactive: false
                    }
                    StatusButton {
                        icon: "delete_sweep"
                        onClicked: ShellState.clearHistory()
                    }
                }
            }
        }

        // --- Media controls (MEDIA-4) ----------------------------------------
        MediaControls {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.mediaHeight
            Layout.minimumHeight: Tokens.mediaHeight
        }

        // --- Battery details (CC-4) ------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            visible: root.hasBattery
            implicitHeight: batteryRow.implicitHeight + Tokens.controlBatteryPad * 2
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1

            RowLayout {
                id: batteryRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.controlBatteryPad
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
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Text {
                    text: root.batteryStateText()
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: text !== ""
                    text: root.batteryTimeText()
                    elide: Text.ElideRight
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
        }

        // --- Calendar bottom widget (dots BottomWidgetGroup) -----------------
        CalendarCard {
            Layout.fillWidth: true
        }

        // --- Session actions (CC-6) ------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            visible: root.sessionOpen
            implicitHeight: sessionColumn.implicitHeight + Tokens.controlCardPad * 2
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1

            ColumnLayout {
                id: sessionColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.controlCardPad
                spacing: Tokens.gapSmall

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
                    implicitHeight: confirmRow.implicitHeight
                        + Tokens.controlSessionConfirmPad * 2
                    radius: Tokens.radiusSmall
                    color: Theme.c.colErrorContainer
                    border.width: Tokens.borderWidth
                    border.color: Theme.c.colError

                    RowLayout {
                        id: confirmRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Tokens.controlSessionConfirmPad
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
    }
}
