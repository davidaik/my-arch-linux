import QtQuick
import "Tokens.js" as Tokens

// Multi-state interaction overlay — dots-hyprland StateOverlay (D-219).
// Fades a StateLayer in for hover/focus/press/drag, clipped to the corner
// radii of the parent surface.
Rectangle {
    id: root

    property bool hover: false
    property bool press: false
    property bool drag: false
    property color contentColor: Theme.c.m3onBackground

    color: "transparent"

    FadeLoader {
        anchors.fill: parent
        shown: root.hover
        sourceComponent: StateLayer {
            layerState: StateLayer.State.Hover
            color: root.contentColor
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
        }
    }
    FadeLoader {
        anchors.fill: parent
        shown: root.focus
        sourceComponent: StateLayer {
            layerState: StateLayer.State.Focus
            color: root.contentColor
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
        }
    }
    FadeLoader {
        anchors.fill: parent
        shown: root.press
        sourceComponent: StateLayer {
            layerState: StateLayer.State.Press
            color: root.contentColor
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
        }
    }
    FadeLoader {
        anchors.fill: parent
        shown: root.drag
        sourceComponent: StateLayer {
            layerState: StateLayer.State.Drag
            color: root.contentColor
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
        }
    }
}
