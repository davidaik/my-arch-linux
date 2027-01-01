import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import "shared"
import "shared/Tokens.js" as Tokens
import "BluetoothDevices.js" as BluetoothDevices

// Bluetooth menu body (BT-1…4, BAR-10, Phase 7, D-128). Backed by BlueZ
// through Quickshell.Bluetooth (SHELL-4), drawn with the shared Panel* parts
// (D-340):
//   BT-1  adapter state and power switch
//   BT-2  connected devices as cards (battery, disconnect, forget) and paired
//         devices as rows; click connects, the opened row can forget
//   BT-3  scan mode discovers new devices; discovered devices can be paired;
//         pairing progress and errors are shown inline
//   BT-4  no adapter / adapter off: inline state, never crashes
PanelBody {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter !== null && adapter.enabled

    icon: powered ? "bluetooth" : "bluetooth_disabled"
    title: "Bluetooth"
    badgeShape: MaterialShape.Shape.Cookie7Sided
    status: {
        if (!adapter)
            return "No Bluetooth adapter"
        if (!powered)
            return "Off"
        return "On · " + (String(adapter.name || "") || "Bluetooth adapter")
    }
    checked: powered
    switchEnabled: adapter !== null
    onToggled: (value) => DeviceState.setBluetooth(value)
    onPoweredChanged: {
        openDevice = null
        connectingDevice = null
        errorText = ""
        startDiscovery()
    }

    property int tick: 0
    property string errorText: ""
    property string pendingPair: ""
    onErrorTextChanged: if (errorText !== "") scrollToTop()
    property var connectingDevice: null
    // Paired device whose row is opened.
    property var openDevice: null

    readonly property var devices: {
        var t = tick
        var list = adapter ? adapter.devices.values.slice() : []
        list.sort(function (a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            if (a.paired !== b.paired)
                return a.paired ? -1 : 1
            // Devices without a name last
            if (BluetoothDevices.hasName(a) !== BluetoothDevices.hasName(b))
                return BluetoothDevices.hasName(a) ? -1 : 1
            var na = String(a.name || a.deviceName || a.address || "")
            var nb = String(b.name || b.deviceName || b.address || "")
            return na.toLowerCase().localeCompare(nb.toLowerCase())
        })
        return list
    }

    readonly property var connectedDevices: devices.filter(function (d) { return d.connected })
    property int connectedCount: 0
    onConnectedDevicesChanged: {
        if (connectedDevices.length > connectedCount)
            scrollToTop()
        connectedCount = connectedDevices.length
    }
    readonly property var pairedDevices: devices.filter(function (d) { return d.paired && !d.connected })
    readonly property var discoveredDevices: devices.filter(function (d) { return !d.paired && !d.connected })

    function stateLabel(d) {
        if (d.state === BluetoothDeviceState.Connecting)
            return "Connecting…"
        if (d.pairing)
            return "Pairing…"
        if (d.connected)
            return "Connected" + (d.batteryAvailable
                ? " · Battery " + Math.round(d.battery * 100) + "%" : "")
        return d.paired ? "Not connected" : "Ready to pair"
    }

    function connectDevice(d) {
        if (!d || d.state !== BluetoothDeviceState.Disconnected)
            return
        errorText = ""
        openDevice = null
        connectingDevice = d
        d.connect()
    }

    function pairDevice(d) {
        if (!d || pendingPair !== "")
            return
        errorText = ""
        pendingPair = String(d.address || "")
        d.pair()
    }

    // Start discovery as soon as the adapter object exists: on the first panel
    // open after shell start Bluetooth.defaultAdapter can still be null when
    // the component completes, which left the scan switch off and the list
    // empty (BT-3, D-145). Retry when the adapter arrives.
    function startDiscovery() {
        if (root.adapter && root.adapter.enabled)
            root.adapter.discovering = true
    }

    Component.onCompleted: startDiscovery()
    onAdapterChanged: startDiscovery()

    Component.onDestruction: {
        if (adapter)
            adapter.discovering = false
    }

    // A failed connection only shows as Connecting → Disconnected (BT-2).
    Connections {
        target: root.connectingDevice
        property bool started: false
        function onStateChanged() {
            const d = root.connectingDevice
            if (d.state === BluetoothDeviceState.Connecting) {
                started = true
                return
            }
            if (started && d.state === BluetoothDeviceState.Disconnected)
                root.errorText = "Could not connect to " + BluetoothDevices.name(d)
                    + " — make sure it is turned on and nearby"
            started = false
            root.connectingDevice = null
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            root.tick = root.tick + 1
            // Pairing finished? Report success or an inline error (BT-3).
            if (root.pendingPair !== "") {
                var list = root.adapter ? root.adapter.devices.values : []
                for (var i = 0; i < list.length; i++) {
                    var d = list[i]
                    if (String(d.address || "") !== root.pendingPair)
                        continue
                    if (d.pairing)
                        return
                    if (d.paired) {
                        root.pendingPair = ""
                        root.connectDevice(d)
                    } else {
                        root.errorText = "Pairing failed — make sure the device is in pairing mode and try again"
                        root.pendingPair = ""
                    }
                    return
                }
            }
        }
    }

    // --- States and errors (BT-3, BT-4) --------------------------------------
    PanelEmpty {
        visible: !root.powered
        icon: "bluetooth_disabled"
        title: root.adapter ? "Bluetooth is turned off" : "No Bluetooth adapter found"
        text: root.adapter ? "Turn it on to connect your devices."
            : "Check that the adapter is present and bluetoothd is running."
    }
    PanelNotice {
        text: root.errorText
    }

    // --- Connected devices (BT-2) --------------------------------------------
    Repeater {
        model: ScriptModel {
            values: root.powered ? root.connectedDevices : []
        }
        delegate: PanelCard {
            required property var modelData

            icon: BluetoothDevices.icon(modelData)
            title: BluetoothDevices.name(modelData)
            subtitle: root.stateLabel(modelData)
            badgeShape: MaterialShape.Shape.Cookie7Sided
            busy: modelData.state === BluetoothDeviceState.Disconnecting
            canForget: modelData.paired
            onDisconnectRequested: modelData.disconnect()
            onForgetRequested: modelData.forget()
        }
    }

    // --- Paired devices (BT-2) -----------------------------------------------
    PanelSection {
        visible: root.powered && root.pairedDevices.length > 0
        title: "Paired devices"

        Repeater {
            id: pairedRows
            model: ScriptModel {
                values: root.pairedDevices
            }
            delegate: PanelRow {
                id: pairedRow
                required property var modelData
                required property int index

                last: index === pairedRows.count - 1
                icon: BluetoothDevices.icon(modelData)
                title: BluetoothDevices.name(modelData)
                subtitle: root.stateLabel(modelData)
                busy: modelData.state === BluetoothDeviceState.Connecting
                rowEnabled: !busy
                expandable: true
                expanded: root.openDevice === modelData
                details: actionsComponent
                onClicked: root.connectDevice(modelData)
                onExpandRequested: root.openDevice = expanded ? null : modelData
                onHeightChanged: if (expanded) root.reveal(pairedRow)
            }
        }
    }

    Component {
        id: actionsComponent

        RowLayout {
            spacing: Tokens.controlConnectedGap

            PanelButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                last: false
                icon: "link"
                text: "Connect"
                onClicked: root.connectDevice(root.openDevice)
            }
            PanelButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                first: false
                icon: "delete"
                text: "Forget"
                onClicked: {
                    const d = root.openDevice
                    root.openDevice = null
                    d.forget()
                }
            }
        }
    }

    // --- New devices (BT-3) --------------------------------------------------
    PanelSection {
        visible: root.powered
        title: "Available devices"
        trailing: PanelButton {
            readonly property bool scanning: root.powered && root.adapter.discovering
            implicitHeight: Tokens.panelSmallButtonHeight
            busy: scanning
            icon: "search"
            text: scanning ? "Stop" : "Scan"
            onClicked: root.adapter.discovering = !scanning
        }

        PanelRow {
            visible: root.discoveredDevices.length === 0
            last: true
            clickable: false
            icon: "bluetooth_searching"
            title: root.powered && root.adapter.discovering
                ? "Looking for devices…" : "No devices found"
            subtitle: "Turn on pairing mode on the device"
        }
        Repeater {
            id: foundRows
            model: ScriptModel {
                values: root.discoveredDevices
            }
            delegate: PanelRow {
                id: foundRow
                required property var modelData
                required property int index

                last: index === foundRows.count - 1
                icon: BluetoothDevices.icon(modelData)
                title: BluetoothDevices.name(modelData)
                subtitle: root.stateLabel(modelData)
                busy: modelData.pairing
                rowEnabled: root.pendingPair === ""
                onClicked: root.pairDevice(modelData)

                PanelButton {
                    implicitHeight: Tokens.panelSmallButtonHeight
                    interactive: foundRow.modelData.pairing || root.pendingPair === ""
                    text: foundRow.modelData.pairing ? "Cancel" : "Pair"
                    onClicked: {
                        if (foundRow.modelData.pairing)
                            foundRow.modelData.cancelPair()
                        else
                            root.pairDevice(foundRow.modelData)
                    }
                }
            }
        }
    }
}
