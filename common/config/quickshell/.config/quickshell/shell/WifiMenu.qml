import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import "shared"
import "shared/Tokens.js" as Tokens

// Wi-Fi menu body (WIFI-1…6, BAR-7, Phase 7, D-127). Backed by NetworkManager
// through Quickshell.Networking (SHELL-4: state comes from the service), drawn
// with the shared Panel* parts (D-340):
//   WIFI-1  state (connected SSID + signal / not connected / radio off) and
//           radio switch (Networking.wifiEnabled)
//   WIFI-2  visible networks (name, signal, security, current marked), rescans
//           on open and every 5 s while open: the connected one as a card,
//           then the saved and the other networks, each by signal
//   WIFI-3  selecting an open/saved network connects; a secured new network
//           opens the password prompt inside its row (connect / cancel / show
//           password, inline error, retry). The prompt is the one bar panel that takes
//           keyboard focus while shown (ShellState.panelKeyboardFocus, D-127)
//   WIFI-4  current network disconnect; saved networks forget (card buttons, or
//           the opened row of a saved network)
//   WIFI-5  wired (Ethernet) status when a link is present
//   WIFI-6  no adapter / radio off / errors shown inline; never crashes
PanelBody {
    id: root

    readonly property bool radioOn: wifiDevice !== null
        && Networking.wifiHardwareEnabled && Networking.wifiEnabled

    icon: radioOn ? "wifi" : "wifi_off"
    title: "Wi-Fi"
    status: {
        if (!wifiDevice)
            return "No Wi-Fi adapter"
        if (!Networking.wifiHardwareEnabled)
            return "Blocked by the hardware switch"
        if (!Networking.wifiEnabled)
            return "Off"
        if (connecting)
            return "Connecting to " + connectingName + "…"
        if (!currentNetwork)
            return "Not connected"
        return loginNeeded ? "Login needed"
            : Networking.connectivity === NetworkConnectivity.Limited
                ? "Connected, no internet" : "Connected"
    }
    checked: radioOn
    switchEnabled: wifiDevice !== null && Networking.wifiHardwareEnabled
    onToggled: (value) => Networking.wifiEnabled = value
    onRadioOnChanged: if (!radioOn) resetConnection()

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
            // By bars, so small changes do not move the rows.
            var sa = signalLevel(a)
            var sb = signalLevel(b)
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

    readonly property var otherNetworks: networks.filter(net => !net.connected)
    readonly property var savedNetworks: otherNetworks.filter(net => net.known)
    readonly property var newNetworks: otherNetworks.filter(net => !net.known)

    // The opened row: the password prompt of a new network, or the actions of
    // a saved one.
    property var openNetwork: null
    property bool promptOpen: false
    property var watchedNetwork: null
    property string password: ""
    property bool connecting: false
    property string connectingName: ""
    property string errorText: ""

    onErrorTextChanged: if (errorText !== "" && !promptOpen) scrollToTop()
    // The opened network went out of range: its row is gone.
    onNetworksChanged: {
        if (openNetwork && networks.indexOf(openNetwork) < 0)
            closeRow()
    }

    function networkName(net) {
        return String(net && net.name || "") || "Hidden network"
    }

    function signalPercent(net) {
        return Math.round(Number(net.signalStrength || 0) * 100)
    }

    // 0…4 bars, with the limits of the bar icon (NetworkIndicator).
    function signalLevel(net) {
        const percent = signalPercent(net)
        return percent > 67 ? 4 : percent > 50 ? 3 : percent > 33 ? 2
            : percent > 17 ? 1 : 0
    }

    function signalIcon(net) {
        return ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar",
            "network_wifi_3_bar", "signal_wifi_4_bar"][signalLevel(net)]
    }

    function networkDetail(net) {
        return securityLabel(net.security) + " · " + signalPercent(net) + "%"
    }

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

    function takesPassword(net) {
        return net.security === WifiSecurityType.Sae
            || net.security === WifiSecurityType.Wpa2Psk
            || net.security === WifiSecurityType.WpaPsk
    }

    // Public networks often need a login on a web page first. NetworkManager's
    // own check page is plain HTTP, so the network can redirect it.
    readonly property bool loginNeeded: Networking.connectivity === NetworkConnectivity.Portal
    function openLoginPage() {
        ShellState.closePanel()
        Quickshell.execDetached(["xdg-open", "http://ping.archlinux.org/nm-check.txt"])
    }

    function selectNetwork(net) {
        if (!net || net.stateChanging)
            return
        errorText = ""
        if (net.connected)
            return
        if (!needsPassword(net) || net.known) {
            closeRow()
            connectTo(net)
        } else if (openNetwork === net) {
            closeRow()
        } else {
            openPasswordPrompt(net)
        }
    }

    function openPasswordPrompt(net) {
        openNetwork = net
        promptOpen = true
        password = ""
        errorText = ""
        ShellState.panelKeyboardFocus = true
    }

    function toggleActions(net) {
        const open = openNetwork === net
        closeRow()
        if (!open)
            openNetwork = net
    }

    function closeRow() {
        openNetwork = null
        promptOpen = false
        password = ""
        errorText = ""
        ShellState.panelKeyboardFocus = false
    }

    function resetConnection() {
        closeRow()
        connecting = false
        watchedNetwork = null
    }

    function connectTo(net, psk) {
        if (!net)
            return
        connecting = true
        connectingName = networkName(net)
        errorText = ""
        watchedNetwork = net
        if (psk !== undefined)
            net.connectWithPsk(psk)
        else
            net.connect()
    }

    function submitPassword() {
        if (!promptOpen || connecting)
            return
        if (password.length === 0) {
            errorText = "Enter the network password"
            return
        }
        connectTo(openNetwork, password)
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
            const net = root.watchedNetwork
            // The password is missing or was changed on the router: ask for it
            // again. connectWithPsk() updates a saved network (D-341).
            if (!root.promptOpen && net && root.takesPassword(net)
                && (reason === ConnectionFailReason.NoSecrets
                    || reason === ConnectionFailReason.WifiAuthTimeout)) {
                root.openPasswordPrompt(net)
                root.errorText = net.known
                    ? "The saved password does not work any more"
                    : "This network needs a password"
                return
            }
            root.errorText = root.reasonText(reason)
        }
        function onConnectedChanged() {
            if (root.watchedNetwork && root.watchedNetwork.connected) {
                root.connecting = false
                root.errorText = ""
                root.closeRow()
                root.scrollToTop()
                root.watchedNetwork = null
            }
        }
    }

    // --- States and errors (WIFI-6) ------------------------------------------
    PanelEmpty {
        visible: !root.radioOn
        icon: "wifi_off"
        title: !root.wifiDevice ? "No Wi-Fi adapter found"
            : !Networking.wifiHardwareEnabled ? "Wi-Fi is blocked" : "Wi-Fi is off"
        text: !root.wifiDevice ? "Check that the wireless card is enabled."
            : !Networking.wifiHardwareEnabled
                ? "A hardware switch (rfkill) turned it off."
                : "Turn it on to see the networks around you."
    }
    // An open prompt shows the error below its field.
    PanelNotice {
        text: root.promptOpen ? "" : root.errorText
    }

    // --- Current connections (WIFI-1, WIFI-4, WIFI-5) ------------------------
    PanelCard {
        visible: root.radioOn && root.currentNetwork !== null
        icon: root.currentNetwork ? root.signalIcon(root.currentNetwork) : ""
        title: root.networkName(root.currentNetwork)
        subtitle: root.currentNetwork ? root.networkDetail(root.currentNetwork) : ""
        busy: root.currentNetwork !== null && root.currentNetwork.stateChanging
        canForget: root.currentNetwork !== null && root.currentNetwork.known
        onDisconnectRequested: root.currentNetwork.disconnect()
        onForgetRequested: root.currentNetwork.forget()

        PanelButton {
            visible: root.loginNeeded || (root.currentNetwork !== null
                && root.currentNetwork.security === WifiSecurityType.Open)
            Layout.fillWidth: true
            icon: "captive_portal"
            text: "Open login page"
            color: root.loginNeeded ? Theme.c.colPrimary : Theme.c.colSecondaryContainerActive
            contentColor: root.loginNeeded ? Theme.c.colOnPrimary
                : Theme.c.colOnSecondaryContainer
            onClicked: root.openLoginPage()
        }
    }
    PanelRow {
        visible: root.wiredLink !== null
        first: true
        last: true
        clickable: false
        icon: "lan"
        title: "Ethernet"
        subtitle: root.wiredLink ? "Connected · "
            + Number(root.wiredLink.linkSpeed || 0) + " Mb/s" : ""
    }

    // --- Networks (WIFI-2, WIFI-3, WIFI-4) -----------------------------------
    PanelSection {
        visible: root.radioOn && root.savedNetworks.length > 0
        title: "Saved networks"

        Repeater {
            model: ScriptModel {
                values: root.savedNetworks
            }
            delegate: networkRow
        }
    }
    PanelSection {
        visible: root.radioOn && root.newNetworks.length > 0
        title: "Available networks"

        Repeater {
            model: ScriptModel {
                values: root.newNetworks
            }
            delegate: networkRow
        }
    }
    PanelEmpty {
        visible: root.radioOn && root.networks.length === 0
        busy: true
        title: "Looking for networks"
        text: "This takes a few seconds."
    }

    // ScriptModel keeps the rows, and a password being typed, when the list
    // changes.
    Component {
        id: networkRow

        PanelRow {
            id: netRow
            required property var modelData
            required property int index

            last: index === (modelData.known ? root.savedNetworks
                : root.newNetworks).length - 1
            icon: root.signalIcon(modelData)
            title: root.networkName(modelData)
            subtitle: busy ? "Connecting…" : root.networkDetail(modelData)
            busy: modelData.stateChanging
                || (root.connecting && root.watchedNetwork === modelData)
            rowEnabled: !root.connecting
            expandable: modelData.known
            expanded: root.openNetwork === modelData
            details: root.promptOpen ? promptComponent : actionsComponent
            onClicked: root.selectNetwork(modelData)
            onExpandRequested: root.toggleActions(modelData)
            onHeightChanged: if (expanded) root.reveal(netRow)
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
                icon: "wifi"
                text: "Connect"
                onClicked: root.selectNetwork(root.openNetwork)
            }
            PanelButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                first: false
                icon: "delete"
                text: "Forget"
                onClicked: {
                    const net = root.openNetwork
                    root.closeRow()
                    net.forget()
                }
            }
        }
    }

    // --- Password prompt (WIFI-3) --------------------------------------------
    Component {
        id: promptComponent

        ColumnLayout {
            spacing: Tokens.gapMedium

            Component.onCompleted: Qt.callLater(passwordField.takeFocus)

            // The field loses the focus while it is disabled.
            Connections {
                target: root
                function onConnectingChanged() {
                    if (!root.connecting)
                        Qt.callLater(passwordField.takeFocus)
                }
            }

            PasswordField {
                id: passwordField
                Layout.fillWidth: true
                text: root.password
                enabled: !root.connecting
                error: root.errorText !== ""
                onEdited: root.password = text
                onAccepted: root.submitPassword()
                onEscapePressed: root.closeRow()
            }
            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.gapLarge
                visible: text !== ""
                text: root.errorText
                wrapMode: Text.Wrap
                color: Theme.c.colError
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapSmall

                Item { Layout.fillWidth: true }
                DialogButton {
                    buttonText: "Cancel"
                    onClicked: root.closeRow()
                }
                DialogButton {
                    variant: "filled"
                    buttonText: root.connecting ? "Connecting…" : "Connect"
                    enabled: !root.connecting
                    onClicked: root.submitPassword()
                }
            }
        }
    }
}
