import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One saved network in Settings > Connections (D-341). Automatic connection
// and metering are saved at once; address, DNS and MAC address are collected
// in `draft` until Apply, because they reconnect the network.
SettingsGroup {
    id: root

    // Entry of `saved` from network-settings.py.
    required property var profile
    // Entry of `active` while connected, otherwise null.
    property var connection: null
    // Another change is running / it is a change of this network.
    property bool locked: false
    property bool busy: false

    property var draft: null
    property bool passwordOpen: false
    property string password: ""

    readonly property var savedForm: ({
        method: profile.method, address: profile.address, prefix: profile.prefix,
        gateway: profile.gateway, dns: profile.dns.join(", "), mac: profile.mac
    })
    readonly property var form: draft || savedForm
    readonly property bool dirty: JSON.stringify(form) !== JSON.stringify(savedForm)
    readonly property bool manual: form.method === "manual"

    signal changeRequested(string command, var data)
    signal forgetRequested()

    function edit(values) {
        draft = Object.assign({}, form, values)
    }

    // Starts from the values in use, which are usually nearly right.
    function setMethod(method) {
        const now = connection
        if (method === "manual" && form.address === "" && now)
            edit({ method: method, address: now.address, prefix: now.prefix, gateway: now.gateway,
                dns: form.dns || now.dns.filter(server => server.indexOf(":") < 0).join(", ") })
        else
            edit({ method: method })
    }

    function discard() {
        // A focused field keeps its text.
        root.forceActiveFocus()
        draft = null
    }

    function apply() {
        changeRequested("address", Object.assign({}, form, {
            address: form.address.trim(), gateway: form.gateway.trim(),
            dns: form.dns.split(/[\s,;]+/).filter(server => server !== "")
        }))
    }

    function savePassword() {
        if (password !== "")
            changeRequested("password", { password: password })
    }

    // Called by the page after a change was saved.
    function changeDone(command) {
        if (command === "address")
            discard()
        if (command === "password")
            closePassword()
    }

    function closePassword() {
        passwordOpen = false
        password = ""
    }

    foldable: true
    title: profile.name
    icon: profile.wifi ? "wifi" : "lan"
    description: busy ? Translation.tr("Applying…")
        : profile.active ? Translation.tr("Connected")
        : !profile.wifi ? Translation.tr("Not connected")
        : profile.inRange ? Translation.tr("In range") : Translation.tr("Out of range")
    onOpenChanged: if (!open) closePassword()

    SettingsSwitchRow {
        icon: "autorenew"
        text: Translation.tr("Connect automatically")
        available: !root.locked
        checked: root.profile.autoconnect
        onToggled: (value) => root.changeRequested("set", { autoconnect: value })
    }
    SettingsChoiceRow {
        icon: "data_usage"
        text: Translation.tr("Metered connection")
        description: Translation.tr("Tells apps to use less data")
        available: !root.locked
        options: [
            { value: "auto", label: Translation.tr("Automatic") },
            { value: "yes", label: Translation.tr("On") },
            { value: "no", label: Translation.tr("Off") }
        ]
        currentValue: root.profile.metered
        onSelected: (value) => root.changeRequested("set", { metered: value })
    }
    SettingsChoiceRow {
        icon: "fingerprint"
        text: Translation.tr("MAC address")
        description: Translation.tr("A random address makes this laptop harder to track")
        wide: true
        available: !root.locked
        options: [
            { value: "", label: Translation.tr("Real") },
            { value: "stable", label: Translation.tr("Random for this network") },
            { value: "random", label: Translation.tr("Random every time") }
        ]
        // "permanent" is the real one by another name.
        currentValue: root.form.mac === "permanent" ? "" : root.form.mac
        onSelected: (value) => root.edit({ mac: value })
    }
    SettingsChoiceRow {
        icon: "tag"
        text: Translation.tr("IP address")
        available: !root.locked
        options: [
            { value: "auto", label: Translation.tr("Automatic") },
            { value: "manual", label: Translation.tr("Manual") }
        ]
        currentValue: root.form.method
        onSelected: (value) => root.setMethod(value)
    }
    SettingsTextRow {
        relevant: root.manual
        icon: "laptop_mac"
        text: Translation.tr("Address of this laptop")
        available: !root.locked
        placeholder: "192.168.1.50"
        value: root.form.address
        onEdited: (value) => root.edit({ address: value })
        onAccepted: root.apply()
    }
    SettingsNumberRow {
        relevant: root.manual
        icon: "lan"
        text: Translation.tr("Prefix length")
        description: Translation.tr("24 is the same as the subnet mask 255.255.255.0")
        available: !root.locked
        value: root.form.prefix
        from: 1
        to: 32
        onEdited: (value) => root.edit({ prefix: value })
    }
    SettingsTextRow {
        relevant: root.manual
        icon: "router"
        text: Translation.tr("Gateway")
        available: !root.locked
        placeholder: "192.168.1.1"
        value: root.form.gateway
        onEdited: (value) => root.edit({ gateway: value })
        onAccepted: root.apply()
    }
    SettingsTextRow {
        icon: "dns"
        text: Translation.tr("DNS servers")
        description: root.manual ? Translation.tr("Separate several with a comma")
            : Translation.tr("Separate several with a comma; empty uses those of the network")
        available: !root.locked
        placeholder: root.manual ? "1.1.1.1, 9.9.9.9" : Translation.tr("Automatic")
        value: root.form.dns
        onEdited: (value) => root.edit({ dns: value })
        onAccepted: root.apply()
    }
    SettingsRow {
        relevant: root.dirty
        searchable: false
        icon: root.busy ? "sync" : "info"
        text: root.busy ? Translation.tr("Applying…") : Translation.tr("Not applied yet")
        description: root.profile.active
            ? Translation.tr("Reconnects the network. The old settings come back if it does not work.")
            : Translation.tr("Used the next time this network connects")

        below: RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.fillWidth: true }
            SettingsButton {
                tonal: true
                enabled: !root.locked
                text: Translation.tr("Discard")
                onClicked: root.discard()
            }
            SettingsButton {
                enabled: !root.locked
                opacity: enabled ? 1 : 0.45
                icon: "check"
                text: Translation.tr("Apply")
                onClicked: root.apply()
            }
        }
    }
    SettingsRow {
        relevant: root.profile.security === "psk"
        icon: "password"
        text: Translation.tr("Password")
        description: root.profile.active && root.passwordOpen
            ? Translation.tr("Reconnects the network. The old settings come back if it does not work.")
            : ""
        stacked: root.passwordOpen
        available: !root.locked

        SettingsButton {
            tonal: true
            text: root.passwordOpen ? Translation.tr("Cancel") : Translation.tr("Change")
            onClicked: {
                if (root.passwordOpen) {
                    root.closePassword()
                    return
                }
                root.passwordOpen = true
                passwordField.takeFocus()
            }
        }

        below: RowLayout {
            visible: root.passwordOpen
            Layout.fillWidth: true
            spacing: 8

            PasswordField {
                id: passwordField
                Layout.fillWidth: true
                filled: true
                placeholder: Translation.tr("New password")
                text: root.password
                onEdited: root.password = text
                onAccepted: root.savePassword()
                onEscapePressed: root.closePassword()
            }
            SettingsButton {
                text: Translation.tr("Save")
                onClicked: root.savePassword()
            }
        }
    }
    SettingsRow {
        icon: "delete"
        text: Translation.tr("Forget this network")
        description: Translation.tr("Removes its password and settings")
        available: !root.locked

        SettingsButton {
            tonal: true
            text: Translation.tr("Forget")
            onClicked: root.forgetRequested()
        }
    }
}
