import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material 3 switch — dots-hyprland StyledSwitch (D-175, D-219).
// 39 x 24 px track (scale 0.75 of the M3 spec), full radius, primary when
// checked and surfaceContainerHighest with an outline border when off; the
// thumb grows to 18 px checked / 21 px pressed and slides with the dots
// expressive fast motion.
Switch {
    id: root

    // Dots calls this `scale`; Item already has a render `scale` property, so
    // we keep the 0.75 size factor separate (D-219).
    property real switchScale: 0.75

    property color activeColor: Theme.c.colPrimary
    property color inactiveColor: Theme.c.colSurfaceContainerHighest

    implicitHeight: 32 * root.switchScale
    implicitWidth: 52 * root.switchScale
    hoverEnabled: true

    PointingHandInteraction {}

    background: Rectangle {
        width: parent.width
        height: parent.height
        radius: Tokens.radiusFull
        color: root.checked ? root.activeColor : root.inactiveColor
        border.width: 2 * root.switchScale
        border.color: root.checked ? root.activeColor : Theme.c.m3outline

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    indicator: Rectangle {
        readonly property bool pressedState: root.pressed || root.down
        width: pressedState ? (28 * root.switchScale)
            : root.checked ? (24 * root.switchScale) : (16 * root.switchScale)
        height: width
        radius: Tokens.radiusFull
        color: root.checked ? Theme.c.m3onPrimary : Theme.c.m3outline
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: root.checked
            ? (pressedState ? (22 * root.switchScale) : 24 * root.switchScale)
            : (pressedState ? (2 * root.switchScale) : 8 * root.switchScale)

        Behavior on anchors.leftMargin {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }
}
