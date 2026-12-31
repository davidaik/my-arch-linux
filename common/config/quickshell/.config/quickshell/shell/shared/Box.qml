import QtQuick

// Row-or-column container — dots-hyprland Box (D-219).
// Grid that flips orientation with `vertical`.
Grid {
    id: root

    property bool vertical: false
    columns: vertical ? 1 : -1
    rows: vertical ? -1 : 1

    property alias spacing: root.rowSpacing
    columnSpacing: rowSpacing
}
