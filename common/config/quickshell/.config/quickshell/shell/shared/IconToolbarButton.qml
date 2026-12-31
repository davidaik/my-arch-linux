import QtQuick
import "Tokens.js" as Tokens

// Square icon toolbar button — dots-hyprland IconToolbarButton (D-219).
// Uses `text` for the symbol ligature name and toggles into secondary
// container colours.
ToolbarButton {
    id: root

    implicitWidth: height

    colBackgroundToggled: Theme.c.colSecondaryContainer
    colBackgroundToggledHover: Theme.c.colSecondaryContainerHover
    colRippleToggled: Theme.c.colSecondaryContainerActive
    property color colText: toggled ? Theme.c.colOnSecondaryContainer
        : Theme.c.colOnSurfaceVariant

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        iconSize: Tokens.controlToggleExpandedIconSize
        text: root.text
        color: root.colText
        animateChange: true
    }
}
