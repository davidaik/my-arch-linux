pragma Singleton

// DeviceState — control-center device states that no system service remembers
// (CC-2, CC-3, SETTINGS-3, D-307).
//
// ~/.config/quickshell-state/device.json:
//   {"session":"<Hyprland instance>","nightLight":false,"gamma":100,
//    "bluetooth":true}
//
// Only the user's own choices are saved, never states seen from outside. They
// are re-applied once per Hyprland session; a shell restart within the session
// only re-reads them. Volume, backlight, Wi-Fi and the power profile are saved
// by their own services. shell.qml starts this singleton with the shell, which
// also starts the night-light schedule before the control center is opened.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import "shared/Tokens.js" as Tokens

Singleton {
    id: root

    property bool nightLight: false
    property int gamma: 100
    property bool bluetooth: true
    property bool loaded: false
    property string savedSession: ""

    readonly property var adapter: Bluetooth.defaultAdapter
    property bool restored: false
    property bool bluetoothOffPending: false

    // Called by shell.qml so the singleton exists from shell start.
    function start() {
        tryRestore()
    }

    function load(text) {
        var p = null
        try {
            p = JSON.parse(String(text || ""))
        } catch (e) {
            p = null
        }
        if (p && typeof p === "object") {
            savedSession = String(p.session || "")
            nightLight = p.nightLight === true
            gamma = clampGamma(p.gamma === undefined ? 100 : p.gamma)
            bluetooth = p.bluetooth !== false
        }
        loaded = true
        tryRestore()
    }

    function save() {
        if (!loaded)
            return
        deviceFile.setText(JSON.stringify({
            session: ShellState.hyprlandInstance,
            nightLight: nightLight,
            gamma: gamma,
            bluetooth: bluetooth
        }, null, 2) + "\n")
    }

    function clampGamma(value) {
        var n = Number(value)
        if (!isFinite(n))
            return 100
        return Math.max(Tokens.controlGammaLowerLimit, Math.min(100, Math.round(n)))
    }

    // Waits for settings.json too: the night-light temperature and schedule
    // live there.
    function tryRestore() {
        if (restored || !loaded || !ShellSettings.loaded)
            return
        restored = true
        // Reading the singleton also starts the automatic schedule.
        var automatic = NightLight.automatic
        if (savedSession === ShellState.hyprlandInstance)
            return
        savedSession = ShellState.hyprlandInstance
        if (nightLight && !automatic)
            NightLight.toggleTemperature(true)
        if (gamma !== 100)
            gammaTimer.restart()
        if (!bluetooth) {
            bluetoothOffPending = true
            bluetoothTimer.restart()
            applyBluetoothOff()
        }
        save()
    }

    function setNightLight(on) {
        if (nightLight === !!on)
            return
        nightLight = !!on
        save()
    }

    function setGamma(value) {
        gamma = clampGamma(value)
        gammaTimer.restart()
    }

    function setBluetooth(on) {
        bluetoothOffPending = false
        if (adapter)
            adapter.enabled = !!on
        bluetooth = !!on
        save()
    }

    // BlueZ powers adapters on at boot and the adapter can appear after the
    // shell, so switching it off waits for a powered adapter.
    function applyBluetoothOff() {
        if (!bluetoothOffPending || !adapter || !adapter.enabled)
            return
        bluetoothOffPending = false
        adapter.enabled = false
    }

    onAdapterChanged: applyBluetoothOff()

    Connections {
        target: root.adapter
        function onEnabledChanged() { root.applyBluetoothOff() }
    }

    Connections {
        target: ShellSettings
        function onLoadedChanged() { root.tryRestore() }
    }

    Timer {
        id: bluetoothTimer
        interval: 15000
        onTriggered: root.bluetoothOffPending = false
    }

    Timer {
        id: gammaTimer
        interval: 120
        onTriggered: {
            root.save()
            // Dots Hyprsunset service: make sure the daemon runs, then set
            // gamma through Hyprland's hyprsunset IPC (retry until the
            // hyprsunset socket is ready — dots races the startup too).
            if (gammaProc.running) {
                restart()
                return
            }
            gammaProc.command = ["bash", "-c",
                "pidof hyprsunset >/dev/null 2>&1 || (hyprsunset >/dev/null 2>&1 &); "
                + "for i in 1 2 3 4 5 6 7 8 9 10; do "
                + "hyprctl hyprsunset gamma " + root.gamma + " 2>/dev/null && exit 0; "
                + "sleep 0.1; done; exit 0"]
            gammaProc.running = true
        }
    }

    Process {
        id: gammaProc
    }

    FileView {
        id: deviceFile
        path: ShellState.stateDir + "/device.json"
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: root.load(deviceFile.text())
        onLoadFailed: root.load("")
    }
}
