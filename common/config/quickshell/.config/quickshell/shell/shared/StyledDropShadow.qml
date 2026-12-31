import QtQuick
import Qt5Compat.GraphicalEffects
import "Tokens.js" as Tokens

// Drop shadow around a target item — dots-hyprland StyledDropShadow (D-219).
DropShadow {
    id: root

    required property var target

    source: target
    anchors.fill: source
    radius: Tokens.radiusVerySmall
    samples: radius * 2 + 1
    color: Theme.c.colShadow
    transparentBorder: true
}
