import QtQuick
import QtQuick.Effects
import Quickshell
import "Tokens.js" as Tokens

// Dots elevation shadow — dots-hyprland StyledRectangularShadow (D-219).
// Blur 0.9 × elevation margin, offset (0, 1), spread 1, `colShadow` colour.
RectangularShadow {
    id: root

    required property var target

    anchors.fill: target
    radius: target.radius
    blur: 0.9 * Tokens.elevationMargin
    offset: Qt.vector2d(0.0, 1.0)
    spread: 1
    color: Theme.c.colShadow
    cached: true
}
