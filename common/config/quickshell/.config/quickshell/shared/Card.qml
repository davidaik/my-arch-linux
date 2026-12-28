import QtQuick
import "Tokens.js" as Tokens

// Shared layered card (D-19, D-23, DESIGN-12): layer 1 surface by default,
// normal radius, 1 px border. Consumers declare their content as children and
// position it inside; use layer 0 colours for free-standing panels.
Rectangle {
    property color layerColor: Theme.c.colLayer1
    property color borderColor: Theme.c.colLayer1Border

    color: layerColor
    border.width: Tokens.borderWidth
    border.color: borderColor
    radius: Tokens.radiusNormal
}
