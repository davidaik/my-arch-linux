import QtQuick
import "Tokens.js" as Tokens

// Draggable widget placed on a WidgetCanvas — dots-hyprland AbstractWidget
// (D-219). MouseArea with drag move and animated position changes; `center()`
// snaps it to the canvas centre.
MouseArea {
    id: root

    property alias animateXPos: xBehavior.enabled
    property alias animateYPos: yBehavior.enabled
    property bool draggable: true

    drag.target: draggable ? root : undefined
    cursorShape: (draggable && containsPress) ? Qt.ClosedHandCursor
        : draggable ? Qt.OpenHandCursor : Qt.ArrowCursor

    function center() {
        root.x = (root.parent.width - root.width) / 2
        root.y = (root.parent.height - root.height) / 2
    }

    Behavior on x {
        id: xBehavior
        NumberAnimation {
            duration: Theme.motion(Tokens.durationDefaultSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
    Behavior on y {
        id: yBehavior
        NumberAnimation {
            duration: Theme.motion(Tokens.durationDefaultSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
}
