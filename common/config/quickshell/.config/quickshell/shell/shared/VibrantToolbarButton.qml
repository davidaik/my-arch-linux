import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Primary-container toolbar button — dots-hyprland VibrantToolbarButton
// (D-219).
ToolbarButton {
    colBackground: Tokens.withAlpha(Theme.c.colPrimaryContainer, 0)
    colBackgroundHover: Theme.c.colPrimaryContainerHover
    colRipple: Theme.c.colPrimaryContainerActive
}
