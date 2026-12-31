import QtQuick
import "Tokens.js" as Tokens

// Menu row button — dots-hyprland MenuButton (D-219). Left-aligned label,
// transparent rest background, 36 px tall.
RippleButton {
    id: root

    buttonRadius: 0
    implicitHeight: 36
    implicitWidth: buttonTextWidget.implicitWidth + 28

    contentItem: StyledText {
        id: buttonTextWidget
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        text: root.buttonText
        horizontalAlignment: Text.AlignLeft
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        color: root.enabled ? Theme.c.m3onSurface : Theme.c.m3outline

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }
}
