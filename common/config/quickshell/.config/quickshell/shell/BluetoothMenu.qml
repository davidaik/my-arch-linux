import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import "shared"
import "shared/Tokens.js" as Tokens

// Bluetooth menu body (BT-1…4, BAR-10, Phase 7, D-128). Backed by BlueZ
// through Quickshell.Bluetooth (SHELL-4):
//   BT-1  adapter state and power switch
//   BT-2  paired devices with state (connected / paired / disconnected);
//         click connects or disconnects
//   BT-3  scan mode discovers new devices; discovered devices can be paired;
//         pairing progress and errors are shown inline
//   BT-4  no adapter / adapter off: inline state, never crashes
Item {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    property int tick: 0
    property string errorText: ""
    property string pendingPair: ""
    property string connectingAddress: ""
    property string disconnectingAddress: ""

    readonly property var devices: {
        var t = tick
        var list = adapter ? adapter.devices.values.slice() : []
        list.sort(function (a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            if (a.paired !== b.paired)
                return a.paired ? -1 : 1
            var na = String(a.name || a.deviceName || a.address || "")
            var nb = String(b.name || b.deviceName || b.address || "")
            return na.toLowerCase().localeCompare(nb.toLowerCase())
        })
        return list
    }

    readonly property var pairedDevices: devices.filter(function (d) { return d.paired || d.connected })
    readonly property var discoveredDevices: devices.filter(function (d) { return !d.paired && !d.connected })

    implicitHeight: col.implicitHeight

    function deviceName(d) {
        var n = String(d.name || "")
        if (n === "")
            n = String(d.deviceName || "")
        if (n === "")
            n = String(d.address || "")
        return n
    }

    function stateLabel(d) {
        if (d.connected) {
            var label = "Connected"
            if (d.batteryAvailable)
                label += " · " + Math.round(d.battery * 100) + "%"
            return label
        }
        if (d.pairing)
            return "Pairing…"
        if (d.paired)
            return "Paired — click to connect"
        return "Available — click Pair"
    }

    function toggleConnect(d) {
        if (!d)
            return
        errorText = ""
        if (d.connected) {
            disconnectingAddress = String(d.address || "")
            d.disconnect()
        } else if (d.paired) {
            connectingAddress = String(d.address || "")
            d.connect()
        } else {
            pairDevice(d)
        }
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
                        d.connect()
                    } else {
                        root.errorText = "Pairing failed — make sure the device is in pairing mode and try again"
                        root.pendingPair = ""
                    }
                    return
                }
            }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.gapSmall

        // --- Adapter row (BT-1) ----------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapMedium

            Icon {
                name: root.adapter && root.adapter.enabled ? "bluetooth" : "bluetooth_disabled"
                size: Tokens.iconSizeLarge
                color: Theme.c.colOnLayer1
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapTiny
                Text {
                    Layout.fillWidth: true
                    text: root.adapter ? (String(root.adapter.name || "") !== "" ? String(root.adapter.name) : "Bluetooth adapter") : "No Bluetooth adapter"
                    elide: Text.ElideRight
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: root.adapter !== null
                    text: root.adapter && root.adapter.enabled
                        ? (root.adapter.discovering ? "Discovering devices…" : "Bluetooth on")
                        : "Bluetooth is off"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
            Switch {
                checked: root.adapter ? root.adapter.enabled : false
                enabled: root.adapter !== null
                onToggled: (value) => {
                    if (root.adapter)
                        DeviceState.setBluetooth(value)
                }
            }
        }

        // --- Inline states / errors (BT-4, BT-3) -----------------------------
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: {
                if (!root.adapter)
                    return "No Bluetooth adapter found — check that the adapter is present and bluetoothd is running."
                if (!root.adapter.enabled)
                    return "Bluetooth is turned off — switch it on above."
                return ""
            }
            wrapMode: Text.Wrap
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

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

        RowLayout {
            Layout.fillWidth: true
            visible: root.adapter !== null && root.adapter.enabled
            spacing: Tokens.gapSmall

            Text {
                Layout.fillWidth: true
                text: "Scan for new devices"
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
            Switch {
                checked: root.adapter ? root.adapter.discovering : false
                enabled: root.adapter !== null && root.adapter.enabled
                onToggled: (value) => {
                    if (root.adapter)
                        root.adapter.discovering = value
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.c.colOutlineVariant
        }

        // --- Paired devices (BT-2) -------------------------------------------
        Text {
            Layout.fillWidth: true
            text: "Paired devices"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightTitle
            textFormat: Text.PlainText
        }
        Text {
            Layout.fillWidth: true
            visible: root.pairedDevices.length === 0
            text: root.adapter && root.adapter.enabled ? "No paired devices" : ""
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(pairedColumn.implicitHeight, Tokens.listMaxHeight / 2)
            visible: root.pairedDevices.length > 0
            contentWidth: width
            contentHeight: pairedColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: pairedColumn
                width: parent.width
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.pairedDevices
                    delegate: MenuRow {
                        id: pairedRow
                        required property var modelData
                        required property int index

                        width: pairedColumn.width
                        icon: modelData.connected ? "bluetooth_connected" : "bluetooth"
                        title: root.deviceName(modelData)
                        subtitle: root.stateLabel(modelData)
                        active: !!modelData.connected
                        rowEnabled: root.adapter && root.adapter.enabled

                        ShellButton {
                            visible: pairedRow.modelData.connected
                            compact: true
                            icon: "link_off"
                            onClicked: pairedRow.modelData.disconnect()
                        }
                        ShellButton {
                            visible: !pairedRow.modelData.connected
                            compact: true
                            icon: "link"
                            onClicked: root.toggleConnect(pairedRow.modelData)
                        }

                        onClicked: root.toggleConnect(modelData)
                    }
                }
            }
        }

        // --- Discovered devices (BT-3) ---------------------------------------
        Text {
            Layout.fillWidth: true
            visible: root.adapter !== null && root.adapter.enabled && root.discoveredDevices.length > 0
            text: "Available devices"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightTitle
            textFormat: Text.PlainText
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(foundColumn.implicitHeight, Tokens.listMaxHeight / 2)
            visible: root.adapter !== null && root.adapter.enabled && root.discoveredDevices.length > 0
            contentWidth: width
            contentHeight: foundColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: foundColumn
                width: parent.width
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.discoveredDevices
                    delegate: MenuRow {
                        id: foundRow
                        required property var modelData
                        required property int index

                        width: foundColumn.width
                        icon: "bluetooth_searching"
                        title: root.deviceName(modelData)
                        subtitle: root.stateLabel(modelData)
                        rowEnabled: root.pendingPair === ""

                        ShellButton {
                            visible: foundRow.modelData.pairing
                            compact: true
                            icon: "close"
                            onClicked: foundRow.modelData.cancelPair()
                        }
                        ShellButton {
                            visible: !foundRow.modelData.pairing
                            compact: true
                            icon: "add_link"
                            text: "Pair"
                            onClicked: root.pairDevice(foundRow.modelData)
                        }

                        onClicked: root.pairDevice(modelData)
                    }
                }
            }
        }
    }
}
