import QtQuick
import "Tokens.js" as Tokens

// Material 3 state layer — dots-hyprland StateLayer (D-219).
Rectangle {
    id: root

    enum State { Hover, Focus, Press, Drag }

    // Named `layerState` (not `state`, which Item owns as the state-machine
    // string) while keeping the dots enum values (D-219).
    property var layerState: StateLayer.State.Hover

    opacity: switch (layerState) {
    case StateLayer.State.Hover: return Tokens.stateHoverOpacity
    case StateLayer.State.Focus: return Tokens.statePressOpacity
    case StateLayer.State.Press: return Tokens.statePressOpacity
    case StateLayer.State.Drag: return 0.16
    default: return 0
    }
}
