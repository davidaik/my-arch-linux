import QtQuick
import "Tokens.js" as Tokens

// Material shape badge with a centred symbol — dots-hyprland
// MaterialShapeWrappedMaterialSymbol (D-219). Default shape is the 4-leaf
// clover with a secondary-container fill and on-secondary-container symbol.
MaterialShape {
    id: root

    property alias text: symbol.text
    property alias iconSize: symbol.iconSize
    property alias font: symbol.font
    property alias colSymbol: symbol.color
    property real padding: 6

    color: Theme.c.colSecondaryContainer
    colSymbol: Theme.c.colOnSecondaryContainer
    shape: MaterialShape.Shape.Clover4Leaf
    implicitSize: Math.max(symbol.implicitWidth, symbol.implicitHeight)
        + padding * 2

    MaterialSymbol {
        id: symbol
        anchors.centerIn: parent
        color: root.colSymbol
    }
}
