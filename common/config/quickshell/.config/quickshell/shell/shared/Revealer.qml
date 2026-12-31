import QtQuick
import "Tokens.js" as Tokens

// Revealer — dots-hyprland Revealer (D-219). Animates its implicit size
// between 0 and the child's size when `reveal` toggles; expects one child.
Item {
    id: root

    property bool reveal: false
    property bool vertical: false

    clip: true
    implicitWidth: (reveal || vertical) ? childrenRect.width : 0
    implicitHeight: (reveal || !vertical) ? childrenRect.height : 0
    visible: reveal || (implicitWidth > 0 && !vertical)
        || (implicitHeight > 0 && vertical)

    Behavior on implicitWidth {
        enabled: !vertical
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }
    Behavior on implicitHeight {
        enabled: vertical
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }
}
