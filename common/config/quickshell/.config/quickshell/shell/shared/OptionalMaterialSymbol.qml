import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Optional leading symbol — dots-hyprland OptionalMaterialSymbol (D-219).
// Renders nothing when `icon` is empty so rows keep their alignment.
Loader {
    id: root

    required property string icon
    property real iconSize: Tokens.fontSizeLarger

    Layout.alignment: Qt.AlignVCenter
    active: root.icon !== undefined && root.icon !== null
        && String(root.icon).length > 0
    visible: active

    sourceComponent: Item {
        // dots OptionalMaterialSymbol: width only; the symbol overflows
        // centred (no implicit height contribution).
        implicitWidth: symbol.implicitWidth

        MaterialSymbol {
            id: symbol
            anchors.centerIn: parent
            text: root.icon
            iconSize: root.iconSize
            color: Theme.c.colOnSecondaryContainer
        }
    }
}
