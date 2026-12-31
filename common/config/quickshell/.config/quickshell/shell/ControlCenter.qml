import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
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
//   - bottom widget group: Calendar / To Do / Timer (dots BottomWidgetGroup,
//     D-227), collapsible
//   - eye protection dialog (dots NightLightDialog, D-227)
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

    // Edit mode for the Android-style quick toggles (CC-2, dots
    // SidebarRightContent editMode): toggled by the Edit circle button in the
    // system row (Android style only). LMB adds/removes a toggle, RMB or
    // press-and-hold toggles its size, the wheel swaps its position; every
    // change persists through ShellSettings.setSidebarQuickToggles.
    property bool editMode: false

    // Quick sliders / quick toggles configuration (SETTINGS-2, D-205 — dots
    // Interface settings). The sliders card shows only when enabled and at
    // least one slider is enabled; toggles are config-driven (order, sizes,
    // columns and style).
    readonly property bool showSliders: ShellSettings.sidebarQuickSlidersEnable
        && (ShellSettings.sidebarQuickSlidersShowBrightness
            || ShellSettings.sidebarQuickSlidersShowVolume
            || ShellSettings.sidebarQuickSlidersShowMic)
    readonly property int toggleColumns: Math.max(1,
        ShellSettings.sidebarQuickTogglesColumns)
    readonly property var androidToggleRows: computeAndroidRows(
        ShellSettings.sidebarQuickToggles || [], toggleColumns)
    // Every toggle type the control center knows about (dots
    // AndroidQuickPanel.availableToggleTypes plus our D-170 panel entries),
    // in the same order as the ShellSettings.normalizeQuickToggles allowlist.
    readonly property var availableToggleTypes: [
        "network", "bluetooth", "idleInhibitor", "easyEffects", "nightLight",
        "dnd", "history", "darkMode", "cloudflareWarp", "gameMode",
        "audio", "wallpaper", "display", "mic", "screenSnip",
        "colorPicker", "onScreenKeyboard", "record", "profile",
        "antiFlashbang"
    ]

    // Eye protection dialog (dots NightLightDialog, D-227), opened by the
    // Night Light / Anti-flashbang toggle's extra action.
    property bool showNightLightDialog: false
    // Toggles not currently in the configured list, shown in the edit-mode
    // "unused toggles" section (dots AndroidQuickPanel.unusedToggleRows).
    readonly property var unusedToggleRows: computeAndroidRows(
        computeUnusedToggles(), toggleColumns)

    // Notification history (CC-5, same data as the history panel; newest
    // first, capped so the sidebar list stays light).
    readonly property var recent: ShellState.history.slice(0, 30)

    // Media card is shown only while a player is actually playing (D-232):
    // no "No media playing" placeholder in the control center (MEDIA-3 empty
    // state stays in MediaControls.qml for standalone use).
    readonly property bool mediaPlaying: {
        const list = Mpris.players.values
        if (!list)
            return false
        for (let i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing)
                return true
        }
        return false
    }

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
        // Anti-flashbang brightness adjustment (D-227): the user's chosen
        // level is the base the dimming multiplier is applied to.
        AntiFlashbang.setBaseBrightness(brightness)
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

    // --- Config-driven quick toggles (SETTINGS-2, D-205) --------------------
    // Wrap the configured toggle list into grid rows, each row filling up to
    // `columns` cells with toggles spanning `size` columns (dots
    // AndroidQuickPanel.toggleRowsForList).
    function computeAndroidRows(list, columns) {
        const rows = []
        let row = []
        let total = 0
        for (let i = 0; i < list.length; i++) {
            const entry = list[i]
            if (!entry)
                continue
            const type = String(entry.type || "")
            if (type === "")
                continue
            const size = Math.max(1, Math.min(columns,
                Math.round(Number(entry.size) || 1)))
            if (total + size > columns && row.length > 0) {
                rows.push(row)
                row = []
                total = 0
            }
            row.push({ "type": type, "size": size })
            total += size
        }
        if (row.length > 0)
            rows.push(row)
        return rows
    }

    function computeUnusedToggles() {
        const configured = ShellSettings.sidebarQuickToggles || []
        const result = []
        for (let i = 0; i < availableToggleTypes.length; i++) {
            const type = availableToggleTypes[i]
            let found = false
            for (let j = 0; j < configured.length; j++) {
                if (configured[j] && String(configured[j].type) === type) {
                    found = true
                    break
                }
            }
            if (!found)
                result.push({ "type": type, "size": 1 })
        }
        return result
    }

    // Normalized copy of the configured toggle list for edit-mode mutations.
    function currentToggleList() {
        const src = ShellSettings.sidebarQuickToggles || []
        const out = []
        for (let i = 0; i < src.length; i++) {
            const entry = src[i] || {}
            const type = String(entry.type || "")
            if (type === "")
                continue
            out.push({
                "type": type,
                "size": Math.max(1, Math.min(2,
                    Math.round(Number(entry.size) || 1)))
            })
        }
        return out
    }

    // dots AndroidQuickToggleButton.toggleEnabled: an unused toggle is
    // appended (1×) when enabled and removed by index when disabled.
    function editToggleEnabled(type) {
        const list = currentToggleList()
        let index = -1
        for (let i = 0; i < list.length; i++) {
            if (list[i].type === type) {
                index = i
                break
            }
        }
        if (index < 0)
            list.push({ "type": type, "size": 1 })
        else
            list.splice(index, 1)
        ShellSettings.setSidebarQuickToggles(list)
    }

    // dots toggleSize: alternate between 1× and 2× width.
    function editToggleSize(index, type) {
        const list = currentToggleList()
        if (index < 0 || index >= list.length)
            return
        if (list[index].type !== type)
            return
        list[index].size = list[index].size === 1 ? 2 : 1
        ShellSettings.setSidebarQuickToggles(list)
    }

    // dots movePositionBy: wheel down moves right, wheel up moves left.
    function editMovePosition(index, type, offset) {
        const list = currentToggleList()
        if (index < 0 || index >= list.length)
            return
        if (list[index].type !== type)
            return
        const target = index + offset
        if (target < 0 || target >= list.length)
            return
        const temp = list[index]
        list[index] = list[target]
        list[target] = temp
        ShellSettings.setSidebarQuickToggles(list)
    }

    function profileIcon() {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return "energy_savings_leaf"
        case PowerProfile.Performance:
            return "local_fire_department"
        default:
            return "airwave"
        }
    }

    function profileLabel() {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return "Saver"
        case PowerProfile.Performance:
            return "Performance"
        default:
            return "Balanced"
        }
    }

    function cycleProfile() {
        if (PowerProfiles.hasPerformanceProfile) {
            switch (PowerProfiles.profile) {
            case PowerProfile.PowerSaver:
                PowerProfiles.profile = PowerProfile.Balanced
                break
            case PowerProfile.Balanced:
                PowerProfiles.profile = PowerProfile.Performance
                break
            case PowerProfile.Performance:
                PowerProfiles.profile = PowerProfile.PowerSaver
                break
            }
        } else {
            PowerProfiles.profile = PowerProfiles.profile === PowerProfile.Balanced
                ? PowerProfile.PowerSaver : PowerProfile.Balanced
        }
    }

    // State and labels for one configured toggle type. Read inside bindings so
    // each QuickToggle / ClassicToggleButton follows the live system state.
    function toggleData(type) {
        switch (String(type || "")) {
        case "network":
            return {
                icon: Networking.wifiEnabled ? "wifi" : "wifi_off",
                name: "Wi-Fi",
                status: root.wifiStatusText(),
                tooltip: (root.currentWifi ? String(root.currentWifi.name)
                    : root.wifiStatusText()) + " | Right-click to configure",
                toggled: Networking.wifiEnabled,
                available: Networking.wifiHardwareEnabled,
                hasAltAction: true,
                badge: false
            }
        case "bluetooth":
            return {
                icon: root.btConnected ? "bluetooth_connected"
                    : (root.btAdapter && root.btAdapter.enabled
                        ? "bluetooth" : "bluetooth_disabled"),
                name: "Bluetooth",
                status: root.bluetoothStatusText(),
                tooltip: (root.btConnected ? root.btDeviceName(root.btConnected)
                    : "Bluetooth") + " | Right-click to configure",
                toggled: root.btAdapter ? root.btAdapter.enabled : false,
                available: root.btAdapter !== null,
                hasAltAction: true,
                badge: false
            }
        case "idleInhibitor":
            return {
                icon: "coffee",
                name: "Keep awake",
                status: ShellState.idleInhibited ? "On" : "Off",
                tooltip: "Keep system awake",
                toggled: ShellState.idleInhibited,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "easyEffects":
            return {
                icon: "graphic_eq",
                name: "EasyEffects",
                status: EasyEffects.active ? "Active" : "Inactive",
                tooltip: "EasyEffects | Right-click to configure",
                toggled: EasyEffects.active,
                available: EasyEffects.available,
                hasAltAction: true,
                badge: false
            }
        case "nightLight":
            return {
                icon: ShellSettings.nightLightAutomatic
                    ? "night_sight_auto" : "bedtime",
                name: "Night Light",
                status: (ShellSettings.nightLightAutomatic ? "Auto, " : "")
                    + (NightLight.temperatureActive ? "Active" : "Inactive"),
                tooltip: "Night Light | Right-click to configure",
                toggled: NightLight.temperatureActive,
                available: true,
                hasAltAction: true,
                badge: false
            }
        case "cloudflareWarp":
            return {
                icon: "cloud_lock",
                name: "Cloudflare WARP",
                status: CloudflareWarp.connected ? "Connected"
                    : (CloudflareWarp.daemonDown ? "Daemon offline" : "Disconnected"),
                tooltip: "Cloudflare WARP (1.1.1.1)",
                toggled: CloudflareWarp.connected,
                available: CloudflareWarp.available,
                hasAltAction: false,
                badge: false
            }
        case "gameMode":
            return {
                icon: "gamepad",
                name: "Game mode",
                status: GameMode.enabled ? "On" : "Off",
                tooltip: "Game mode",
                toggled: GameMode.enabled,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "antiFlashbang": {
            const afEnabled = AntiFlashbang.enabled
            const afWeak = AntiFlashbang.weak
            return {
                icon: afEnabled ? (afWeak ? "sunny_snowing" : "flash_off")
                    : "flash_on",
                name: afEnabled ? (afWeak ? "Anti-flash: Weak"
                    : "Anti-flash: Strong") : "Anti-flashbang",
                status: afEnabled ? (afWeak ? "Weak" : "Strong") : "Off",
                tooltip: "Anti-flashbang: " + (afEnabled
                    ? (afWeak ? "Weak" : "Strong") : "Off"),
                toggled: afEnabled,
                available: true,
                hasAltAction: true,
                badge: false
            }
        }
        case "onScreenKeyboard":
            return {
                icon: ShellState.oskOpen ? "keyboard_hide" : "keyboard",
                name: "Virtual Keyboard",
                status: ShellState.oskOpen ? "On" : "Off",
                tooltip: "On-screen keyboard",
                toggled: ShellState.oskOpen,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "dnd":
            return {
                icon: ShellState.dnd ? "notifications_paused"
                    : "do_not_disturb_on",
                name: "Do Not Disturb",
                status: ShellState.dnd ? "On" : "Off",
                tooltip: "Do Not Disturb",
                toggled: ShellState.dnd,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "history":
            return {
                icon: "notifications",
                name: "History",
                status: "",
                tooltip: "Notification history",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: ShellState.unread > 0 && !ShellState.dnd
            }
        case "darkMode":
            return {
                icon: "contrast",
                name: "Dark Mode",
                status: Theme.isDark ? "Dark" : "Light",
                tooltip: "Dark Mode",
                toggled: Theme.isDark,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "audio":
            return {
                icon: root.outMuted ? "volume_off" : "volume_up",
                name: "Audio output",
                status: root.outMuted ? "Muted" : "Unmuted",
                tooltip: "Audio output | Right-click for volume mixer & device selector",
                toggled: !root.outMuted,
                available: root.sinkAudio !== null,
                hasAltAction: true,
                badge: false
            }
        case "wallpaper":
            return {
                icon: "wallpaper",
                name: "Wallpaper",
                status: "",
                tooltip: "Wallpaper",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "display":
            return {
                icon: "monitor",
                name: "Displays",
                status: "",
                tooltip: "Displays",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "mic":
            return {
                icon: root.micMuted ? "mic_off" : "mic",
                name: "Microphone",
                status: root.micMuted ? "Muted" : "Unmuted",
                tooltip: "Audio input | Right-click for volume mixer & device selector",
                toggled: !root.micMuted,
                available: root.sourceAudio !== null,
                hasAltAction: true,
                badge: false
            }
        case "screenSnip":
            return {
                icon: "screenshot_region",
                name: "Screen snip",
                status: "",
                tooltip: "Screen snip",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "colorPicker":
            return {
                icon: "colorize",
                name: "Color picker",
                status: "",
                tooltip: "Color picker",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "record":
            return {
                icon: ShellState.recording ? "stop_circle" : "videocam",
                name: "Record",
                status: ShellState.recording ? "Recording" : "Idle",
                tooltip: "Record screen",
                toggled: ShellState.recording,
                available: true,
                hasAltAction: false,
                badge: false
            }
        case "profile":
            return {
                icon: root.profileIcon(),
                name: "Power profile",
                status: root.profileLabel(),
                tooltip: "Click to cycle through power profiles",
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        default:
            return {
                icon: "circle",
                name: String(type || ""),
                status: "",
                tooltip: String(type || ""),
                toggled: false,
                available: true,
                hasAltAction: false,
                badge: false
            }
        }
    }

    function activateToggle(type) {
        switch (String(type || "")) {
        case "network":
            Networking.wifiEnabled = !Networking.wifiEnabled
            break
        case "bluetooth":
            if (root.btAdapter)
                root.btAdapter.enabled = !root.btAdapter.enabled
            break
        case "idleInhibitor":
            ShellState.toggleIdleInhibited()
            break
        case "easyEffects":
            EasyEffects.toggle()
            break
        case "nightLight":
            NightLight.toggleTemperature()
            break
        case "cloudflareWarp":
            CloudflareWarp.toggle()
            break
        case "gameMode":
            GameMode.toggle()
            break
        case "antiFlashbang":
            AntiFlashbang.cycle()
            break
        case "onScreenKeyboard":
            ShellState.oskOpen = !ShellState.oskOpen
            break
        case "dnd":
            ShellState.setDnd(!ShellState.dnd)
            break
        case "history":
            root.openPanelFromCenter("notifications")
            break
        case "darkMode":
            ShellState.setDark(!Theme.isDark)
            break
        case "audio":
            if (root.sinkAudio) {
                root.sinkAudio.muted = !root.outMuted
                root.outMuted = !root.outMuted
            }
            break
        case "wallpaper":
            ShellState.openOverlay("wallpaper")
            break
        case "display":
            root.openPanelFromCenter("display")
            break
        case "mic":
            if (root.sourceAudio) {
                root.sourceAudio.muted = !root.micMuted
                root.micMuted = !root.micMuted
            }
            break
        case "screenSnip":
            root.takeScreenSnip()
            break
        case "colorPicker":
            Quickshell.execDetached(["hyprpicker", "-a"])
            break
        case "record":
            ShellState.toggleRecording()
            break
        case "profile":
            root.cycleProfile()
            break
        }
    }

    function altActivateToggle(type) {
        switch (String(type || "")) {
        case "network":
            root.openPanelFromCenter("wifi")
            break
        case "bluetooth":
            root.openPanelFromCenter("bluetooth")
            break
        case "audio":
        case "mic":
            root.openPanelFromCenter("audio")
            break
        case "nightLight":
        case "antiFlashbang":
            root.showNightLightDialog = true
            break
        case "easyEffects":
            Quickshell.execDetached(["bash", "-c",
                "easyeffects || flatpak run com.github.wwmm.easyeffects"])
            ShellState.closePanel()
            break
        default:
            root.activateToggle(type)
        }
    }

    // Region screenshot: prefer the dots `region` IPC when present, falling
    // back to the repo screenshot helper (UtilButtons.qml pattern).
    function takeScreenSnip() {
        Quickshell.execDetached(["bash", "-c",
            "qs -c shell ipc call region screenshot >/dev/null 2>&1 || "
            + "bash \"$HOME/.config/hypr/scripts/screenshot.sh\" region"])
    }

    Component.onCompleted: {
        syncAudio()
        refreshBrightness()
        EasyEffects.fetchAvailability()
        EasyEffects.fetchActiveState()
        CloudflareWarp.fetchStatus()
        AntiFlashbang.refresh()
        GameMode.refresh()
        NightLight.fetchState()
    }

    Connections {
        target: ShellState
        function onPanelChanged() {
            if (ShellState.panel === "control") {
                // D-233: re-probe WARP whenever the control center opens so a
                // daemon started after the shell came up is picked up.
                CloudflareWarp.fetchAvailability()
                CloudflareWarp.fetchStatus()
            } else {
                root.showNightLightDialog = false
            }
        }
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
        property string tooltipText: ""
        property bool toggled: false
        property bool hovered: buttonMouse.containsMouse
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
        StyledToolTip {
            text: button.tooltipText
            extraVisibleCondition: true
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

    // Classic quick toggle (dots ClassicQuickPanel / ClassicQuickToggleButton):
    // 40 px icon button in a layer-1 card; left click toggles, right click
    // runs the alt action (open the Wi-Fi / Bluetooth / Audio panel).
    component ClassicToggleButton: Rectangle {
        id: classicButton

        property string icon: "circle"
        property bool toggled: false
        property bool available: true
        property bool hasAlt: false
        property bool badge: false

        signal activated()
        signal altActivated()

        width: Tokens.controlSystemButtonSize
        height: width
        radius: toggled && hasAlt ? Tokens.radiusSmall
            : (toggled ? Tokens.radiusNormal : width / 2)
        opacity: available ? 1 : 0.45
        color: {
            if (toggled) {
                if (classicMouse.pressed) return Theme.c.colPrimaryActive
                if (classicMouse.containsMouse) return Theme.c.colPrimaryHover
                return Theme.c.colPrimary
            }
            if (classicMouse.pressed) return Theme.c.colLayer2Active
            if (classicMouse.containsMouse) return Theme.c.colLayer2Hover
            return Theme.c.colLayer2
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        Icon {
            anchors.centerIn: parent
            name: classicButton.icon
            size: Tokens.controlSystemIconSize
            fill: classicButton.toggled ? 1 : 0
            color: classicButton.toggled
                ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
        }

        Rectangle {
            visible: classicButton.badge && !classicButton.toggled
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Tokens.controlToggleBadgeMargin
            width: Tokens.controlToggleBadgeSize
            height: width
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary
        }

        MouseArea {
            id: classicMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: classicButton.available
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton && classicButton.hasAlt)
                    classicButton.altActivated()
                else
                    classicButton.activated()
            }
        }
    }

    // --- Layout -------------------------------------------------------------

    // Dots SidebarRightContent surface + shared StyledRectangularShadow
    // (D-204, D-219): elevation blur 0.9 * elevationMargin (9), offset (0, 1).
    StyledRectangularShadow {
        target: sidebarBackground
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

                    // Edit quick toggles (CC-2, dots SidebarRightContent):
                    // Android style only — toggles the in-place quick-toggle
                    // layout editor (LMB enable/disable, RMB/press-and-hold
                    // size, wheel swap position).
                    CircleButton {
                        visible: ShellSettings.sidebarQuickTogglesStyle === "android"
                        icon: "edit"
                        toggled: root.editMode
                        // Dots tooltip, shown only while edit mode is on
                        // (D-223: no hover tooltips in normal use).
                        tooltipText: root.editMode
                            ? "Edit quick toggles\nLMB to enable/disable\nRMB to toggle size\nScroll to swap position"
                            : ""
                        onClicked: root.editMode = !root.editMode
                    }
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

        // --- Quick sliders (CC-3, SETTINGS-2, D-205) --------------------------
        // Visibility follows the dots Interface settings: the card shows only
        // when ShellSettings.sidebarQuickSlidersEnable is on and at least one
        // of the brightness / volume / mic sliders is enabled.
        Rectangle {
            Layout.fillWidth: true
            visible: root.showSliders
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
                    visible: ShellSettings.sidebarQuickSlidersShowBrightness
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
                    visible: ShellSettings.sidebarQuickSlidersShowVolume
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
                    visible: ShellSettings.sidebarQuickSlidersShowMic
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

        // --- Quick toggles (CC-2, POWER-2, SETTINGS-2, D-205) -----------------
        // Config-driven: ShellSettings.sidebarQuickToggles (order/sizes),
        // sidebarQuickTogglesColumns and sidebarQuickTogglesStyle ("android"
        // = dots AndroidQuickPanel grid, "classic" = dots ClassicQuickPanel
        // compact icon buttons). Dots AndroidQuickPanel sits directly on the
        // layer-0 sidebar (no card): 6 px padding and 6 px gaps.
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
                        * (root.toggleColumns - 1))
                    / root.toggleColumns)

                // Android style: rows filled by size spanning the configured
                // column count.
                Column {
                    visible: ShellSettings.sidebarQuickTogglesStyle === "android"
                    width: parent.width
                    spacing: Tokens.controlToggleSpacing

                    Repeater {
                        model: root.androidToggleRows
                        delegate: Row {
                            id: toggleRow
                            required property var modelData
                            required property int index
                            // Flat index of this row's first toggle in
                            // ShellSettings.sidebarQuickToggles (dots
                            // AndroidQuickPanel startingIndex).
                            readonly property int startingIndex: {
                                const rows = root.androidToggleRows
                                let sum = 0
                                for (let i = 0; i < index; i++)
                                    sum += rows[i].length
                                return sum
                            }
                            spacing: Tokens.controlToggleSpacing

                            Repeater {
                                model: toggleRow.modelData
                                delegate: QuickToggle {
                                    required property var modelData
                                    required property int index
                                    readonly property var toggleInfo: root.toggleData(modelData.type)
                                    cellWidth: togglesColumn.cellWidth
                                    cellSize: modelData.size
                                    icon: toggleInfo.icon
                                    name: toggleInfo.name
                                    status: toggleInfo.status
                                    tooltipText: toggleInfo.tooltip
                                    toggled: toggleInfo.toggled
                                    available: toggleInfo.available
                                    hasAltAction: toggleInfo.hasAltAction
                                    badge: toggleInfo.badge
                                    editMode: root.editMode
                                    toggleType: modelData.type
                                    buttonIndex: toggleRow.startingIndex + index
                                    onActivated: root.activateToggle(modelData.type)
                                    onAltActivated: root.altActivateToggle(modelData.type)
                                    onEditToggleEnabled: root.editToggleEnabled(modelData.type)
                                    onEditToggleSize: root.editToggleSize(
                                        toggleRow.startingIndex + index, modelData.type)
                                    onEditMovePosition: (offset) => root.editMovePosition(
                                        toggleRow.startingIndex + index, modelData.type, offset)
                                }
                            }
                        }
                    }

                    // Edit-mode divider (dots AndroidQuickPanel FadeLoader):
                    // separates the configured toggles from the unused ones.
                    Rectangle {
                        visible: root.editMode
                        x: Tokens.controlToggleHeight / 2
                        width: parent.width - Tokens.controlToggleHeight
                        height: 1
                        color: Theme.c.colOutlineVariant
                    }

                    // Edit-mode unused toggles (dots AndroidQuickPanel
                    // unusedRows): every available toggle type not currently
                    // configured, rendered as 1× cells so LMB can add it.
                    Repeater {
                        model: root.editMode ? root.unusedToggleRows : []
                        delegate: Row {
                            id: unusedToggleRow
                            required property var modelData
                            spacing: Tokens.controlToggleSpacing

                            Repeater {
                                model: unusedToggleRow.modelData
                                delegate: QuickToggle {
                                    required property var modelData
                                    readonly property var toggleInfo: root.toggleData(modelData.type)
                                    cellWidth: togglesColumn.cellWidth
                                    cellSize: modelData.size
                                    icon: toggleInfo.icon
                                    name: toggleInfo.name
                                    status: toggleInfo.status
                                    tooltipText: toggleInfo.tooltip
                                    toggled: toggleInfo.toggled
                                    available: toggleInfo.available
                                    hasAltAction: toggleInfo.hasAltAction
                                    badge: toggleInfo.badge
                                    editMode: root.editMode
                                    toggleType: modelData.type
                                    buttonIndex: -1
                                    onEditToggleEnabled: root.editToggleEnabled(modelData.type)
                                }
                            }
                        }
                    }
                }

                // Classic style: compact icon button panel in a layer-1 card
                // (right-click runs the panel alt action).
                Rectangle {
                    visible: ShellSettings.sidebarQuickTogglesStyle === "classic"
                    width: parent.width
                    height: classicFlow.implicitHeight
                        + Tokens.controlTogglePadding * 2
                    radius: Tokens.radiusNormal
                    color: Theme.c.colLayer1

                    Flow {
                        id: classicFlow
                        x: Tokens.controlTogglePadding
                        y: Tokens.controlTogglePadding
                        width: parent.width - Tokens.controlTogglePadding * 2
                        spacing: Tokens.controlToggleSpacing

                        Repeater {
                            model: ShellSettings.sidebarQuickToggles || []
                            delegate: ClassicToggleButton {
                                required property var modelData
                                readonly property var toggleInfo: root.toggleData(modelData.type)
                                icon: toggleInfo.icon
                                toggled: toggleInfo.toggled
                                available: toggleInfo.available
                                hasAlt: toggleInfo.hasAltAction
                                badge: toggleInfo.badge
                                onActivated: root.activateToggle(modelData.type)
                                onAltActivated: root.altActivateToggle(modelData.type)
                            }
                        }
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

                // Dots shared NotificationListView (D-219): grouped by app,
                // right-click expands, drag/middle-click dismisses.
                NotificationListView {
                    id: notificationList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: statusRow.top
                    anchors.bottomMargin: Tokens.controlNotificationMargin
                    clip: true
                    spacing: Tokens.gapTiny
                    notifications: root.recent
                    onDismissRequested: (entry) => ShellState.dismissEntry(entry)
                    onInvokeRequested: (entry) => ShellState.invokeEntry(entry)
                }

                // Empty placeholder (dots PagePlaceholder "Nothing", D-219).
                PagePlaceholder {
                    anchors.fill: parent
                    anchors.bottomMargin: Tokens.controlNotificationStatusHeight
                    visible: root.recent.length === 0
                        && notificationsCard.height > 140
                    icon: "notifications_active"
                    title: "Nothing"
                    description: ""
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

        // --- Media controls (MEDIA-4, D-232) ---------------------------------
        // Visible only while media is playing; hides the whole card (and
        // collapses its layout space) otherwise.
        MediaControls {
            visible: root.mediaPlaying
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.mediaHeight
            Layout.minimumHeight: Tokens.mediaHeight
        }

        // --- Bottom widget group: Calendar / To Do / Timer (dots
        // BottomWidgetGroup, D-227) -------------------------------------------
        // No session card here since D-182: session actions live only in the
        // full-screen session screen (opened by the power button above).
        SidebarBottomGroup {
            Layout.fillWidth: true
        }
    }

    // --- Eye protection dialog (dots NightLightDialog, D-227) ----------------
    NightLightDialog {
        id: nightLightDialog
        anchors.fill: parent
        show: root.showNightLightDialog
        gamma: root.gamma
        brightnessValue: root.brightness
        brightnessAvailable: root.brightnessAvailable
        onGammaMoved: (v) => root.setGamma(v)
        onBrightnessMoved: (v) => root.setBrightness(v)
        onDismiss: root.showNightLightDialog = false
    }
}
