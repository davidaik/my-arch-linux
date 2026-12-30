import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Circular/hoverable icon button used in the dots-style bar (D-170): transparent
// at rest, layer-1 hover/active fill, secondary-container when toggled, full
// radius (dots RippleButton defaults). `showHover` lets the parent bar side
// highlight the button while the pointer is anywhere in that side (dots binds
// the logo and indicator buttons to the side MouseArea).
Rectangle {
    id: root

    property bool toggled: false
    property bool showHover: false
    property bool hovered: mouse.containsMouse || showHover
    property bool pressed: mouse.pressed
    property bool interactive: true
    property int acceptedButtons: Qt.LeftButton

    signal clicked()

    radius: Tokens.radiusFull
    color: {
        if (toggled)
            return hovered ? Theme.c.colSecondaryContainerHover
                : Theme.c.colSecondaryContainer
        if (pressed)
            return Theme.c.colLayer1Active
        if (hovered)
            return Theme.c.colLayer1Hover
        return "transparent"
    }
    opacity: enabled ? 1 : 0.45

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: root.acceptedButtons
        onClicked: root.clicked()
    }
}
