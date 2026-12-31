import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dialog action row — dots-hyprland WindowDialogButtonRow (D-182, D-219).
// 4 px spaced right-aligned row pulling up against the card padding.
RowLayout {
    id: root

    spacing: Tokens.sessionButtonRowGap
    Layout.margins: -8
    Layout.topMargin: 0
}
