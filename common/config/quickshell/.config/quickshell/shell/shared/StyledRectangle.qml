import QtQuick

// Layer-aware rectangle — dots-hyprland StyledRectangle (D-219).
// `contentLayer` picks the surface token: Background (layer 0), Pane (layer
// 1), Group (layer 2), Subgroup (layer 3), Control (layer 4).
Rectangle {
    id: root

    enum ContentLayer { Background, Pane, Group, Subgroup, Control }
    property var contentLayer: StyledRectangle.ContentLayer.Pane

    color: switch (contentLayer) {
    case StyledRectangle.ContentLayer.Background: return Theme.c.colLayer0
    case StyledRectangle.ContentLayer.Pane: return Theme.c.colLayer1
    case StyledRectangle.ContentLayer.Group: return Theme.c.colLayer2
    case StyledRectangle.ContentLayer.Subgroup: return Theme.c.colLayer3
    case StyledRectangle.ContentLayer.Control: return Theme.c.colLayer4
    default: return Theme.c.colLayer1
    }
}
