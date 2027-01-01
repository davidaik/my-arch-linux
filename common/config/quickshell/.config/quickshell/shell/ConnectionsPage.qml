import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import "shared"
import "BluetoothDevices.js" as BluetoothDevices

// Connections page of the Settings window (CONN-1…6, D-341): what the Wi-Fi
// and Bluetooth panels have no room for. Connecting, scanning and pairing stay
// in the panels.
//   CONN-1  values of the connections in use, with copy buttons
//   CONN-2  saved networks, also those out of range (SavedNetworkGroup.qml)
//   CONN-3  address, DNS and MAC address per network; restored when the
//           network does not come back
//   CONN-4  join a hidden network (HiddenNetworkGroup.qml)
//   CONN-5  Bluetooth name and visibility of this laptop
//   CONN-6  paired devices: name, automatic connection, wake-up, forget
// Quickshell.Networking cannot change saved profiles, so the network part goes
// through scripts/network-settings.py (libnm). Passwords go to its stdin.
SettingsPage {
    id: root

    property bool active: false
    property string helper: Quickshell.shellPath("scripts/network-settings.py")

    property var network: ({ hasWifi: false, wifiEnabled: false, active: [], saved: [] })
    property bool loaded: false
    property bool failed: false
    // Change being made: { command, data, group }.
    property var change: null
    readonly property string changingUuid: change ? String(change.data.uuid || "") : ""

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var pairedDevices: adapter
        ? adapter.devices.values.filter(device => device.paired) : []
    property string nameDraft: ""

    signal message(string text, bool isError)
    // The window asks with its confirm dialog and then calls accept().
    signal confirmRequested(string title, string text, var accept)

    function profileOf(uuid) {
        return network.saved.find(profile => profile.uuid === uuid) || null
    }

    // Shows a saved change at once; the watcher confirms it within a second.
    function patchProfile(uuid, values) {
        network = Object.assign({}, network, {
            saved: network.saved.map(profile => profile.uuid === uuid
                ? Object.assign({}, profile, values) : profile)
        })
    }

    function startChange(command, data, group) {
        if (change)
            return
        change = { command: command, data: data, group: group }
        changeProc.command = ["python3", helper, command]
        changeProc.result = ""
        changeProc.running = true
    }

    function finishChange(result) {
        const done = change
        change = null
        if (!done)
            return
        if (!result.ok) {
            message(errorText(result.code), true)
            return
        }
        const data = done.data
        if (done.command === "set" || done.command === "address") {
            const values = Object.assign({}, data)
            if (values.method === "auto")
                Object.assign(values, { address: "", prefix: 24, gateway: "" })
            patchProfile(data.uuid, values)
        }
        if (done.command === "hidden")
            done.group.joined()
        else if (done.command !== "forget")
            done.group.changeDone(done.command)
        const texts = {
            applied: Translation.tr("Reconnected with the new settings"),
            joined: Translation.tr("Connected to") + " " + data.ssid
        }
        if (texts[result.code])
            message(texts[result.code], false)
        else if (done.command !== "set" && done.command !== "forget")
            message(Translation.tr("Saved"), false)
    }

    function errorText(code) {
        const texts = {
            reverted: Translation.tr("The network did not come back, so the old settings were restored"),
            offline: Translation.tr("The old settings were restored, but the network did not reconnect"),
            invalid: Translation.tr("NetworkManager did not accept these settings"),
            missing: Translation.tr("This network is no longer saved"),
            badAddress: Translation.tr("The IP address is not valid"),
            badPrefix: Translation.tr("The prefix length is not valid"),
            badGateway: Translation.tr("The gateway must be another address in the same network"),
            badDns: Translation.tr("A DNS server is not a valid address"),
            needDns: Translation.tr("A manual address needs at least one DNS server"),
            badPassword: Translation.tr("The password must have 8 to 63 characters"),
            badSsid: Translation.tr("The network name is too long"),
            noWifi: Translation.tr("Wi-Fi is off"),
            joinFailed: Translation.tr("Could not join. Check the name, security and password.")
        }
        return texts[code] || Translation.tr("The change did not work")
    }

    function speedText(connection) {
        if (connection.speed <= 0)
            return ""
        return connection.speed + " Mbit/s" + (connection.frequency > 0
            ? " · " + (connection.frequency < 3000 ? "2.4" : connection.frequency < 5925 ? "5" : "6")
                + " GHz" : "")
    }

    function renameLaptop() {
        const name = nameDraft.trim()
        if (name === "" || !adapter || name === adapter.name || renameProc.running)
            return
        renameProc.command = ["bluetoothctl", "system-alias", name]
        renameProc.running = true
    }

    Process {
        id: watchProc
        running: root.active
        command: ["python3", root.helper, "watch"]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    root.network = JSON.parse(line)
                    root.loaded = true
                    root.failed = false
                } catch (e) {
                    console.warn("network-settings.py:", e)
                }
            }
        }
        onExited: if (root.active) root.failed = true
    }

    Process {
        id: changeProc
        property string result: ""
        stdinEnabled: true
        onStarted: write(JSON.stringify(root.change.data) + "\n")
        stdout: StdioCollector {
            onStreamFinished: changeProc.result = this.text
        }
        onExited: {
            let result = { ok: false, code: "failed" }
            try {
                result = JSON.parse(changeProc.result)
            } catch (e) {
                console.warn("network-settings.py gave no result")
            }
            root.finishChange(result)
        }
    }

    Process {
        id: renameProc
        onExited: (code) => root.message(code === 0 ? Translation.tr("Saved")
            : Translation.tr("The change did not work"), code !== 0)
    }

    SettingsGroup {
        available: root.failed

        SettingsRow {
            searchable: false
            icon: "error"
            text: Translation.tr("Network settings are not available")
            description: Translation.tr("NetworkManager did not answer")
        }
    }

    Repeater {
        model: ScriptModel {
            values: root.network.active.map(connection => connection.uuid)
        }

        delegate: SettingsGroup {
            id: current

            required property string modelData
            // Empty for a moment while a closed connection is removed.
            readonly property var connection: root.network.active.find(c => c.uuid === modelData)
                || ({ name: "", address: "", gateway: "", dns: [], address6: "", mac: "", speed: 0 })

            title: Translation.tr("Connected to") + " " + connection.name

            SettingsCopyRow {
                icon: "tag"
                text: Translation.tr("IP address")
                value: current.connection.address
            }
            SettingsCopyRow {
                icon: "tag"
                text: Translation.tr("IPv6 address")
                value: current.connection.address6
            }
            SettingsCopyRow {
                icon: "router"
                text: Translation.tr("Gateway")
                value: current.connection.gateway
            }
            SettingsCopyRow {
                icon: "dns"
                text: Translation.tr("DNS servers")
                value: current.connection.dns.join(", ")
            }
            SettingsCopyRow {
                icon: "fingerprint"
                text: Translation.tr("MAC address")
                value: current.connection.mac
            }
            SettingsInfoRow {
                relevant: value !== ""
                icon: "speed"
                text: Translation.tr("Link speed")
                value: root.speedText(current.connection)
            }
        }
    }

    SettingsFoldList {
        title: Translation.tr("Saved networks")
        available: root.loaded

        Repeater {
            model: ScriptModel {
                values: root.network.saved.map(profile => profile.uuid)
            }

            delegate: SavedNetworkGroup {
                id: saved

                required property string modelData

                profile: root.profileOf(modelData) || ({ uuid: modelData, name: "", wifi: true,
                    active: false, inRange: false, security: "open", autoconnect: false,
                    metered: "auto", mac: "", method: "auto", address: "", prefix: 24,
                    gateway: "", dns: [] })
                connection: root.network.active.find(c => c.uuid === modelData) || null
                locked: root.change !== null
                busy: root.changingUuid === modelData && root.change.command !== "set"
                onChangeRequested: (command, data) => root.startChange(command,
                    Object.assign({ uuid: modelData }, data), saved)
                onForgetRequested: root.confirmRequested(
                    Translation.tr("Forget") + " " + profile.name + "?",
                    profile.security === "open"
                        ? Translation.tr("Its settings are removed from this laptop.")
                        : Translation.tr("You need the password to connect again."),
                    () => root.startChange("forget", { uuid: modelData }, null))
            }
        }

        HiddenNetworkGroup {
            id: hiddenNetwork
            available: root.network.hasWifi
            locked: root.change !== null
            busy: root.change !== null && root.change.command === "hidden"
            onJoinRequested: (data) => root.startChange("hidden", data, hiddenNetwork)
        }
    }

    SettingsGroup {
        title: Translation.tr("Bluetooth")

        SettingsRow {
            relevant: root.adapter === null
            searchable: false
            icon: "bluetooth_disabled"
            text: Translation.tr("No Bluetooth adapter")
        }
        SettingsTextRow {
            relevant: root.adapter !== null
            icon: "badge"
            text: Translation.tr("Name of this laptop")
            description: Translation.tr("Other devices see this name")
            value: root.adapter ? root.adapter.name : ""
            actionText: Translation.tr("Rename")
            onEdited: (value) => root.nameDraft = value
            onAccepted: root.renameLaptop()
            onActionClicked: root.renameLaptop()
        }
        SettingsSwitchRow {
            relevant: root.adapter !== null
            icon: "visibility"
            text: Translation.tr("Visible to other devices")
            description: !available ? Translation.tr("Bluetooth is off")
                : root.adapter.discoverableTimeout > 0
                    ? Translation.tr("Turns off by itself after a few minutes") : ""
            available: root.adapter !== null && root.adapter.enabled
            checked: root.adapter !== null && root.adapter.discoverable
            onToggled: (value) => root.adapter.discoverable = value
        }
    }

    SettingsFoldList {
        title: Translation.tr("Paired devices")
        available: root.pairedDevices.length > 0

        Repeater {
            model: ScriptModel {
                values: root.pairedDevices
            }

            delegate: SettingsGroup {
                id: device

                required property var modelData
                property string draft: ""

                function rename() {
                    // An empty name brings back the one of the device itself.
                    if (draft.trim() !== modelData.name)
                        modelData.name = draft.trim()
                    device.forceActiveFocus()
                }

                foldable: true
                title: modelData ? BluetoothDevices.name(modelData) : ""
                icon: modelData ? BluetoothDevices.icon(modelData) : "bluetooth"
                description: modelData && modelData.connected
                    ? Translation.tr("Connected") : Translation.tr("Not connected")
                onOpenChanged: draft = modelData.name

                SettingsTextRow {
                    icon: "edit"
                    text: Translation.tr("Name")
                    description: Translation.tr("Only changes on this laptop")
                    placeholder: device.modelData ? device.modelData.deviceName : ""
                    value: device.modelData ? device.modelData.name : ""
                    actionText: Translation.tr("Rename")
                    onEdited: (value) => device.draft = value
                    onAccepted: device.rename()
                    onActionClicked: device.rename()
                }
                SettingsSwitchRow {
                    icon: "autorenew"
                    text: Translation.tr("Connect automatically")
                    description: Translation.tr("The device may connect without asking")
                    checked: device.modelData !== null && device.modelData.trusted
                    onToggled: (value) => device.modelData.trusted = value
                }
                SettingsSwitchRow {
                    // BlueZ supports this for input devices only.
                    relevant: device.modelData !== null
                        && String(device.modelData.icon).indexOf("input-") === 0
                    icon: "bedtime_off"
                    text: Translation.tr("Wake the laptop")
                    description: Translation.tr("Using the device ends sleep")
                    checked: device.modelData !== null && device.modelData.wakeAllowed
                    onToggled: (value) => device.modelData.wakeAllowed = value
                }
                SettingsRow {
                    icon: "delete"
                    text: Translation.tr("Forget this device")
                    description: Translation.tr("It has to be paired again")

                    SettingsButton {
                        tonal: true
                        text: Translation.tr("Forget")
                        onClicked: root.confirmRequested(
                            Translation.tr("Forget") + " " + device.title + "?",
                            Translation.tr("It has to be paired again"),
                            () => device.modelData.forget())
                    }
                }
            }
        }
    }
}
