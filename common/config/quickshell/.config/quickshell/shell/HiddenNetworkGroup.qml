import QtQuick
import QtQuick.Layouts
import "shared"

// Form for a network that does not announce its name (D-341).
SettingsGroup {
    id: root

    property bool busy: false
    property bool locked: false
    property string ssid: ""
    property string security: "psk"
    property string password: ""
    readonly property bool complete: ssid !== "" && (security === "open" || password !== "")

    signal joinRequested(var data)

    function join() {
        if (complete && !locked)
            joinRequested({ ssid: ssid, security: security,
                password: security === "open" ? "" : password })
    }

    function joined() {
        root.forceActiveFocus()
        open = false
        ssid = ""
        password = ""
    }

    foldable: true
    title: Translation.tr("Join a hidden network")
    icon: "add"
    description: busy ? Translation.tr("Connecting…")
        : Translation.tr("For a network that does not show its name")
    onOpenChanged: if (!open) password = ""

    SettingsTextRow {
        icon: "wifi_find"
        text: Translation.tr("Network name")
        available: !root.locked
        value: root.ssid
        onEdited: (value) => root.ssid = value
        onAccepted: root.join()
    }
    SettingsChoiceRow {
        icon: "encrypted"
        text: Translation.tr("Security")
        available: !root.locked
        options: [
            { value: "psk", label: "WPA2" },
            { value: "sae", label: "WPA3" },
            { value: "open", label: Translation.tr("None") }
        ]
        currentValue: root.security
        onSelected: (value) => root.security = value
    }
    SettingsRow {
        relevant: root.security !== "open"
        icon: "password"
        text: Translation.tr("Password")
        available: !root.locked

        below: PasswordField {
            filled: true
            Layout.fillWidth: true
            text: root.password
            onEdited: root.password = text
            onAccepted: root.join()
            onEscapePressed: root.open = false
        }
    }
    SettingsRow {
        searchable: false
        icon: root.busy ? "sync" : "wifi_add"
        text: root.busy ? Translation.tr("Connecting…") : Translation.tr("Join this network")
        description: Translation.tr("It is saved for the next time")

        SettingsButton {
            enabled: root.complete && !root.locked
            opacity: enabled ? 1 : 0.45
            text: Translation.tr("Join")
            onClicked: root.join()
        }
    }
}
