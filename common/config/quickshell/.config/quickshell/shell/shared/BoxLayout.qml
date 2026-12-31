import QtQuick
import QtQuick.Layouts

// Layout row-or-column container — dots-hyprland BoxLayout (D-219).
GridLayout {
    id: root

    property bool vertical: false
    columns: vertical ? 1 : -1
    rows: vertical ? -1 : 1

    property alias spacing: root.rowSpacing
    columnSpacing: rowSpacing
}
