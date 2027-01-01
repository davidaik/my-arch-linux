import QtQuick
import "shared"

// One choice out of a long list, as a dropdown with a filter (D-316, D-208).
SettingsRow {
    id: root

    property var options: []
    property var value: ""

    signal selected(var value)

    ConfigDropdown {
        implicitWidth: Math.min(252, root.width * 0.45)
        options: root.options
        value: root.value
        onSelected: (value) => root.selected(value)
    }
}
