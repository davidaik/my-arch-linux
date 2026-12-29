import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import "shared"
import "shared/Tokens.js" as Tokens

// Wi-Fi menu body (WIFI-1…6, BAR-7, Phase 7, D-127). Backed by NetworkManager
// through Quickshell.Networking (SHELL-4: state comes from the service):
//   WIFI-1  state (connected SSID + signal / not connected / radio off) and
//           radio switch (Networking.wifiEnabled)
//   WIFI-2  visible networks (name, signal, security, current marked), rescans
//           on open and every 5 s while open, connected first then signal
//   WIFI-3  selecting an open/saved network connects; a secured new network
//           opens the inline password prompt (connect / cancel / show password,
//           inline error, retry). The prompt is the one bar panel that takes
//           keyboard focus while shown (ShellState.panelKeyboardFocus, D-127)
//   WIFI-4  current network disconnect; saved networks forget
//   WIFI-5  wired (Ethernet) status when a link is present
//   WIFI-6  no adapter / radio off / errors shown inline; never crashes
Item {
    id: root

    readonly property var wifiDevice: {
        var devs = Networking.devices.values
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi)
                return devs[i]
        }
        return null
    }
    readonly property var wiredLink: {
        var devs = Networking.devices.values
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wired && devs[i].hasLink)
                return devs[i]
        }
        return null
    }

    // Re-evaluated as the tick advances so ordering and "current" follow live
    // state changes from NetworkManager (SHELL-4).
    property int tick: 0

    readonly property var networks: {
        var t = tick
        var list = wifiDevice ? wifiDevice.networks.values.slice() : []
        list.sort(function (a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            var sa = Number(a.signalStrength || 0)
            var sb = Number(b.signalStrength || 0)
            if (sb !== sa)
                return sb - sa
            return String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
        })
        return list
    }

    readonly property var currentNetwork: {
        var t = tick
        for (var i = 0; i < networks.length; i++) {
            if (networks[i].connected)
                return networks[i]
        }
        return null
    }

    property var promptNetwork: null
    property var watchedNetwork: null
    property string password: ""
    property bool showPassword: false
    property bool connecting: false
    property string connectingName: ""
    property string errorText: ""

    implicitHeight: col.implicitHeight

    function securityLabel(security) {
        if (security === WifiSecurityType.Open || security === WifiSecurityType.Owe)
            return "Open"
        if (security === WifiSecurityType.Sae)
            return "WPA3"
        if (security === WifiSecurityType.Wpa2Psk || security === WifiSecurityType.WpaPsk)
            return "WPA2"
        if (security === WifiSecurityType.StaticWep || security === WifiSecurityType.DynamicWep)
            return "WEP"
        if (security === WifiSecurityType.WpaEap || security === WifiSecurityType.Wpa2Eap)
            return "Enterprise"
        return "Secured"
    }

    function needsPassword(net) {
        return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe
    }

    function selectNetwork(net) {
        if (!net || net.stateChanging)
            return
        errorText = ""
        if (net.connected)
            return
        if (!needsPassword(net) || net.known) {
            connectTo(net)
        } else {
            openPasswordPrompt(net)
        }
    }

    function openPasswordPrompt(net) {
        promptNetwork = net
        password = ""
        showPassword = false
        errorText = ""
        ShellState.panelKeyboardFocus = true
        Qt.callLater(() => passwordField.takeFocus())
    }

    function closePasswordPrompt() {
        promptNetwork = null
        password = ""
        showPassword = false
        ShellState.panelKeyboardFocus = false
    }

    function connectTo(net, psk) {
        if (!net)
            return
        connecting = true
        connectingName = String(net.name || "")
        errorText = ""
        watchedNetwork = net
        if (psk !== undefined)
            net.connectWithPsk(psk)
        else
            net.connect()
    }

    function submitPassword() {
        if (!promptNetwork)
            return
        if (password.length === 0) {
            errorText = "Enter the network password"
            return
        }
        connectTo(promptNetwork, password)
    }

    function reasonText(reason) {
        if (reason === ConnectionFailReason.WifiAuthTimeout)
            return "Authentication timed out — check the password and try again"
        if (reason === ConnectionFailReason.WifiNetworkLost)
            return "Network not found — rescan and try again"
        if (reason === ConnectionFailReason.WifiClientFailed
            || reason === ConnectionFailReason.WifiClientDisconnected)
            return "Connection failed — check the password and try again"
        if (reason === ConnectionFailReason.NoSecrets)
            return "A password is required for this network"
        return "Could not connect — try again"
    }

    Component.onCompleted: {
        if (wifiDevice)
            wifiDevice.scannerEnabled = true
    }

    Component.onDestruction: {
        if (wifiDevice)
            wifiDevice.scannerEnabled = false
        ShellState.panelKeyboardFocus = false
    }

    // Periodic rescan while the menu is open (WIFI-2) and a light state tick
    // so ordering/current follow live service changes.
    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: {
            if (root.wifiDevice)
                root.wifiDevice.scannerEnabled = true
            root.tick = root.tick + 1
        }
    }

    Connections {
        target: root.watchedNetwork
        function onConnectionFailed(reason) {
            root.connecting = false
            if (reason === ConnectionFailReason.NoSecrets && root.watchedNetwork
                && !root.watchedNetwork.known) {
                root.openPasswordPrompt(root.watchedNetwork)
                root.errorText = "This network needs a password"
                return
            }
            root.errorText = root.reasonText(reason)
        }
        function onConnectedChanged() {
            if (root.watchedNetwork && root.watchedNetwork.connected) {
                root.connecting = false
                root.errorText = ""
                root.closePasswordPrompt()
                root.watchedNetwork = null
            }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.gapSmall

        // --- Radio switch and state (WIFI-1) ---------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.gapMedium

            Icon {
                name: Networking.wifiEnabled ? "wifi" : "wifi_off"
                size: Tokens.iconSizeLarge
                color: Theme.c.colOnLayer1
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapTiny
                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!root.wifiDevice)
                            return "No Wi-Fi adapter"
                        if (!Networking.wifiHardwareEnabled)
                            return "Wi-Fi blocked by hardware switch"
                        if (!Networking.wifiEnabled)
                            return "Wi-Fi is off"
                        if (root.currentNetwork)
                            return "Connected to " + String(root.currentNetwork.name || "")
                                + " · " + Math.round(Number(root.currentNetwork.signalStrength || 0) * 100) + "%"
                        return "Not connected"
                    }
                    elide: Text.ElideRight
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: root.wiredLink !== null
                    text: root.wiredLink ? "Ethernet connected · " + Number(root.wiredLink.linkSpeed || 0) + " Mb/s" : ""
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
            Switch {
                checked: Networking.wifiEnabled
                enabled: root.wifiDevice !== null && Networking.wifiHardwareEnabled
                onToggled: (value) => Networking.wifiEnabled = value
            }
        }

        // --- Inline errors / states (WIFI-6) ---------------------------------
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: {
                if (!root.wifiDevice)
                    return "No Wi-Fi adapter found — check that the wireless card is enabled."
                if (!Networking.wifiHardwareEnabled)
                    return "Wi-Fi is blocked by a hardware switch (rfkill)."
                if (!Networking.wifiEnabled)
                    return "Wi-Fi is turned off — switch it on above."
                return ""
            }
            wrapMode: Text.Wrap
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        // --- Password prompt (WIFI-3) ----------------------------------------
        Rectangle {
            Layout.fillWidth: true
            visible: root.promptNetwork !== null
            implicitHeight: promptCol.implicitHeight + Tokens.gapMedium * 2
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer2Border

            ColumnLayout {
                id: promptCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.gapMedium
                spacing: Tokens.gapSmall

                Text {
                    Layout.fillWidth: true
                    text: "Connect to " + (root.promptNetwork ? String(root.promptNetwork.name || "") : "")
                    elide: Text.ElideRight
                    color: Theme.c.colOnLayer2
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall

                    TextField {
                        id: passwordField
                        Layout.fillWidth: true
                        placeholder: "Password"
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        text: root.password
                        enabled: !root.connecting
                        onEdited: root.password = text
                        onAccepted: root.submitPassword()
                        onEscapePressed: root.closePasswordPrompt()
                    }
                    ShellButton {
                        compact: true
                        icon: root.showPassword ? "visibility_off" : "visibility"
                        selected: root.showPassword
                        onClicked: root.showPassword = !root.showPassword
                    }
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
                    spacing: Tokens.gapSmall

                    Item { Layout.fillWidth: true }
                    ShellButton {
                        compact: true
                        text: "Cancel"
                        onClicked: root.closePasswordPrompt()
                    }
                    ShellButton {
                        compact: true
                        icon: "wifi"
                        text: root.connecting ? "Connecting…" : "Connect"
                        primary: true
                        enabled: !root.connecting
                        onClicked: root.submitPassword()
                    }
                }
            }
        }

        // Connecting / error feedback outside the prompt (WIFI-6)
        Text {
            Layout.fillWidth: true
            visible: root.promptNetwork === null && root.errorText !== ""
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
            visible: root.connecting && root.promptNetwork === null
            text: "Connecting to " + root.connectingName + "…"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.c.colOutlineVariant
        }

        // --- Network list (WIFI-2/3/4) ---------------------------------------
        Text {
            Layout.fillWidth: true
            visible: root.networks.length === 0
            text: root.wifiDevice && Networking.wifiEnabled ? "No networks found — scanning…" : ""
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(netColumn.implicitHeight, Tokens.listMaxHeight)
            visible: root.networks.length > 0
            contentWidth: width
            contentHeight: netColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: netColumn
                width: parent.width
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.networks
                    delegate: MenuRow {
                        id: netRow
                        required property var modelData
                        required property int index

                        width: netColumn.width
                        icon: modelData.connected ? "wifi" : "wifi_find"
                        title: (String(modelData.name || "") !== "" ? String(modelData.name) : "Hidden network")
                            + (modelData.connected ? "  ·  Connected" : "")
                        subtitle: root.securityLabel(modelData.security) + " · "
                            + Math.round(Number(modelData.signalStrength || 0) * 100) + "%"
                            + (modelData.known && !modelData.connected ? " · saved" : "")
                            + (modelData.stateChanging ? " · connecting…" : "")
                        active: !!modelData.connected
                        rowEnabled: !root.connecting

                        ShellButton {
                            visible: netRow.modelData.connected
                            compact: true
                            icon: "link_off"
                            onClicked: netRow.modelData.disconnect()
                        }
                        ShellButton {
                            visible: netRow.modelData.known
                            compact: true
                            icon: "delete"
                            onClicked: netRow.modelData.forget()
                        }

                        onClicked: root.selectNetwork(modelData)
                    }
                }
            }
        }
    }
}
