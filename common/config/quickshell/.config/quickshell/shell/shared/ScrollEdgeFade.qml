import QtQuick
import "Tokens.js" as Tokens

// Fades the edges of a scrollable list — dots-hyprland ScrollEdgeFade (D-219).
// `target` must expose atXBeginning/atXEnd or atYBeginning/atYEnd (ListView,
// Flickable). `color` defaults to the layer-1 surface the list sits on.
Item {
    id: root

    z: 99
    required property Item target
    property real fadeSize: Theme.isDark ? 40 : 20
    property color color: Theme.c.colLayer1Base
    property bool vertical: true

    anchors.fill: target

    component EdgeGradient: Rectangle {
        id: gradientRect
        required property bool shown
        height: root.vertical ? root.fadeSize : parent.height
        width: root.vertical ? parent.width : root.fadeSize
        opacity: shown ? 1 : 0
        visible: opacity > 0
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0.0; color: root.color }
            GradientStop {
                position: 1.0
                color: Tokens.withAlpha(root.color, 0)
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    EdgeGradient {
        anchors {
            top: parent.top
            left: parent.left
            right: root.vertical ? parent.right : undefined
            bottom: root.vertical ? undefined : parent.bottom
        }
        shown: !(root.vertical ? root.target.atYBeginning
            : root.target.atXBeginning)
    }
    EdgeGradient {
        anchors {
            bottom: parent.bottom
            right: parent.right
            left: root.vertical ? parent.left : undefined
            top: root.vertical ? undefined : parent.top
        }
        shown: !(root.vertical ? root.target.atYEnd : root.target.atXEnd)
        rotation: 180
    }
}
