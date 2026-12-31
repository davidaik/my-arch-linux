import QtQuick
import QtQuick.Effects
import "Tokens.js" as Tokens

// SVG/icon colouriser — dots-hyprland Colorizer (D-219). Tints a dark source
// image to `sourceColor` using a MultiEffect colorization with brightness
// matching the target colour's HSL lightness.
MultiEffect {
    id: root

    property color sourceColor: "black"

    colorization: 1
    colorizationColor: sourceColor
    brightness: 1 - sourceColor.hslLightness

    Behavior on colorizationColor {
        ColorAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
}
