import QtQuick
import "shared"

// One choice out of a list, as a dropdown (D-316, D-208). The menu has a filter
// box unless `filterable` is false (D-345).
SettingsRow {
    id: root

    property var options: []
    property var value: ""
    property bool filterable: true

    signal selected(var value)

    ConfigDropdown {
        implicitWidth: Math.min(252, root.width * 0.45)
        options: root.options
        value: root.value
        filterable: root.filterable
        onSelected: (value) => root.selected(value)
    }
}
