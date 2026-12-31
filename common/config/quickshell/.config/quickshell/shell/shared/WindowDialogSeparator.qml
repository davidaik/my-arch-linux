import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dialog section separator — dots-hyprland WindowDialogSeparator (D-219).
Rectangle {
    implicitHeight: 1
    color: Theme.c.colOutline
    Layout.fillWidth: true
    Layout.leftMargin: -Tokens.radiusLarge
    Layout.rightMargin: -Tokens.radiusLarge
    Layout.topMargin: -8
    Layout.bottomMargin: -8
}
