import QtQuick
import "Tokens.js" as Tokens

// Selectable dialog list row — dots-hyprland DialogListItem (D-219).
RippleButton {
    id: root

    property bool active: false

    horizontalPadding: Tokens.radiusLarge
    verticalPadding: Tokens.fontSizeSmaller
    clip: true
    pointingHandCursor: !active
    implicitWidth: contentItem.implicitWidth + horizontalPadding * 2
    implicitHeight: contentItem.implicitHeight + verticalPadding * 2
    buttonRadius: 0

    colBackground: Tokens.withAlpha(Theme.c.colLayer3, 0)
    colBackgroundHover: active ? colBackground : Theme.c.colLayer3Hover
    colRipple: Theme.c.colLayer3Active

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationDefaultSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
}
