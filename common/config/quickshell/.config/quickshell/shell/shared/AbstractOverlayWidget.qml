import QtQuick

// Overlay widget base — dots-hyprland AbstractOverlayWidget (D-219).
// Non-visual base adding pin/click-through state for overlay widgets.
AbstractWidget {
    id: root

    property bool pinned: false
    property bool clickthrough: true
}
