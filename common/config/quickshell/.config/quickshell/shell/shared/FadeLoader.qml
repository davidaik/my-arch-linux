import QtQuick
import "Tokens.js" as Tokens

// Fade-in/out loader — dots-hyprland FadeLoader (D-219, moved from the shell
// root in D-219). Keeps the source component active only while visible
// (opacity > 0) and animates the opacity change with the dots fast motion.
Loader {
    id: root

    property bool shown: true
    property alias fade: opacityBehavior.enabled
    property alias animation: opacityBehavior.animation

    opacity: shown ? 1 : 0
    visible: opacity > 0
    active: opacity > 0

    Behavior on opacity {
        id: opacityBehavior
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
}
