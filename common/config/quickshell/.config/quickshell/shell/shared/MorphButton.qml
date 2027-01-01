import QtQuick
import "Tokens.js" as Tokens

// Corner-morphing button surface — Material 3 Expressive control center
// (D-308). The left and right corner pairs rest at `leftRadius`/`rightRadius`
// and spring to `pressedRadius` while pressed, so single, split and connected
// buttons share one behaviour. Hover and press are state layers in
// `contentColor`. Callers place their icon or text as children.
Rectangle {
    id: root

    property real leftRadius: height / 2
    property real rightRadius: leftRadius
    property real pressedRadius: Tokens.controlRadiusPressed
    // Connected buttons keep their inner corners while pressed.
    property bool morphLeft: true
    property bool morphRight: true
    property color contentColor: Theme.c.colOnLayer3
    // Lets a caller morph or tint the surface from another input area.
    property bool interactive: true
    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed

    signal clicked()
    signal altClicked()

    // Opaque base colours: the plain layer tokens are thin overlays meant for
    // the layer directly below.
    color: Theme.c.colLayer3Base
    topLeftRadius: pressed && morphLeft ? pressedRadius : leftRadius
    bottomLeftRadius: topLeftRadius
    topRightRadius: pressed && morphRight ? pressedRadius : rightRadius
    bottomRightRadius: topRightRadius

    component Spring: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }

    Behavior on topLeftRadius { Spring {} }
    Behavior on topRightRadius { Spring {} }
    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        bottomLeftRadius: root.bottomLeftRadius
        topRightRadius: root.topRightRadius
        bottomRightRadius: root.bottomRightRadius
        color: root.contentColor
        opacity: root.pressed ? Tokens.statePressOpacity
            : (root.hovered ? Tokens.stateHoverOpacity : 0)
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton)
                root.altClicked()
            else
                root.clicked()
        }
    }
}
