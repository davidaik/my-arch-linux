import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Horizontal row of setting controls (dots-hyprland ConfigRow, D-189):
// 4 px spacing, optionally equal-width cells (`uniform`).
RowLayout {
    property bool uniform: false

    Layout.fillWidth: true
    spacing: Tokens.settingsRowSpacing
    uniformCellSizes: uniform
}
