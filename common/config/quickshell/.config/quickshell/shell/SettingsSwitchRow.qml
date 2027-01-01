import "shared"

// On/off setting (D-316); the whole row toggles. Controlled: bind `checked`.
SettingsRow {
    id: root

    property bool checked: false

    signal toggled(bool value)

    clickable: true
    onClicked: toggled(!checked)

    MaterialSwitch {
        checked: root.checked
    }
}
