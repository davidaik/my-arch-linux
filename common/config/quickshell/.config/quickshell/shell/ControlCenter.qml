import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Control center body — dots-hyprland `ii` right-sidebar control center
// (CC-1…6, BAR-7…13, POWER-2, MEDIA-4, D-126, D-170, D-172, D-204).
//
// Hosted full-height on the right edge by SidebarRight.qml (dots sidebarRight
// geometry: layer 0, 19 px radius, 5 px top/bottom/right margin, 445 px
// surface, elevation shadow) and draws the dots SidebarRightContent surface.
// Composition follows dots SidebarRightContent:
//   - system row: uptime pill + reload/settings/power circle buttons
//   - quick sliders card: brightness, output volume + mute, mic + mute (CC-3)
//   - quick toggles card: dots Android-style grid — Wi-Fi, Bluetooth, DND,
//     dark/light, audio, wallpaper, Displays, History (CC-2, D-170 entries)
//     and the power-profile selector (CC-2, POWER-2)
//   - notifications card: list + DND/count/Clear all status row (CC-5)
//   - media controls card (MEDIA-4)
//   - collapsible calendar bottom widget (dots BottomWidgetGroup)
// Session actions live only in the full-screen session screen since D-182
// (dots SidebarRightContent behaviour): the power circle button opens it.
Item {
    id: root

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinkAudio: sink && sink.audio ? sink.audio : null
    readonly property var sourceAudio: source && source.audio ? source.audio : null
    // Battery details are not a control-center card: they are the tooltip on
    // the bar battery indicator (BatteryTooltip.qml, dots BatteryPopup,
    // POWER-4, D-178).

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
    property string uptimeText: "0h, 0m"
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

    // Entry points for the dedicated panels (BAR-7…10/12, D-170): the Wi-Fi,
    // Bluetooth and Audio toggles open their panel from the text area and the
    // Displays / History toggles open theirs directly; only one panel is open
    // at a time (SHELL-2).
    function openPanelFromCenter(name) {
        ShellState.togglePanel(name, ShellState.panelScreen, ShellState.panelAnchorX)
    }

    Component.onCompleted: {
        syncAudio()
        refreshBrightness()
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

    // --- Layout -------------------------------------------------------------

    // Dots SidebarRightContent surface + StyledRectangularShadow (D-204):
    // elevation blur 0.9 * elevationMargin (9), offset (0, 1), spread 1.
    RectangularShadow {
        anchors.fill: sidebarBackground
        radius: sidebarBackground.radius
        blur: 0.9 * Tokens.elevationMargin
        offset: Qt.vector2d(0.0, 1.0)
        spread: 1
        color: Theme.c.colShadow
        cached: true
    }

    Rectangle {
        id: sidebarBackground
        anchors.fill: parent
        radius: Tokens.controlSidebarRadius
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
    }

    ColumnLayout {
        id: col
        anchors.fill: sidebarBackground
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
                    // Settings app (D-202): a standalone Quickshell window
                    // (`settings.qml`), like dots SidebarRightContent — close
                    // the sidebar and launch `qs -p` detached.
                    CircleButton {
                        icon: "settings"
                        onClicked: {
                            ShellState.closePanel()
                            Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("settings.qml")])
                        }
                    }
                    // Session screen (SESS-1, D-182) — dots SidebarRightContent
                    // power button: opens the full-screen session screen.
                    CircleButton {
                        icon: "power_settings_new"
                        onClicked: ShellState.toggleOverlay("session")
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

        // --- Calendar bottom widget (dots BottomWidgetGroup) -----------------
        // No session card here since D-182: session actions live only in the
        // full-screen session screen (opened by the power button above).
        CalendarCard {
            Layout.fillWidth: true
        }
    }
}
