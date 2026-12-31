import QtQuick
import "Tokens.js" as Tokens

// Material 3 dialog button — dots-hyprland DialogButton (D-182, D-219).
// Full-radius text button: 36 px tall, 14 px side padding, 15 px primary
// label (or outline when disabled), transparent layer-3 rest background.
RippleButton {
    id: root

    property color colEnabled: Theme.c.colPrimary
    property color colDisabled: Theme.c.m3outline
    property alias colText: buttonTextWidget.color

    padding: 14
    horizontalPadding: Tokens.sessionDialogButtonPad
    implicitHeight: Tokens.sessionDialogButtonHeight
    implicitWidth: buttonTextWidget.implicitWidth + Tokens.sessionDialogButtonPad * 2
    buttonRadius: Tokens.radiusFull

    colBackground: Tokens.withAlpha(Theme.c.colLayer3, 0)
    colBackgroundHover: Theme.c.colLayer3Hover
    colRipple: Theme.c.colLayer3Active

    contentItem: StyledText {
        id: buttonTextWidget
        anchors.fill: parent
        anchors.leftMargin: Tokens.sessionDialogButtonPad
        anchors.rightMargin: Tokens.sessionDialogButtonPad
        text: root.buttonText
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        color: root.enabled ? root.colEnabled : root.colDisabled

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }
}
