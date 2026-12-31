import QtQuick
import "Tokens.js" as Tokens

// Tooltip bubble content — dots-hyprland StyledToolTipContent (D-193, D-219).
// Grows from 0 x 0 and fades in when `shown` turns true; inverse-surface fill
// with 10 x 5 px padding and verysmall radius.
Item {
    id: root

    required property string text
    property bool shown: false
    property real horizontalPadding: Tokens.tooltipPadH
    property real verticalPadding: Tokens.tooltipPadV
    property alias font: tooltipTextObject.font

    implicitWidth: tooltipTextObject.implicitWidth + 2 * root.horizontalPadding
    implicitHeight: tooltipTextObject.implicitHeight + 2 * root.verticalPadding

    Rectangle {
        id: backgroundRectangle
        anchors {
            bottom: root.bottom
            horizontalCenter: root.horizontalCenter
        }
        color: Theme.c.colTooltip
        radius: Tokens.radiusVerySmall
        opacity: shown ? 1 : 0
        implicitWidth: shown
            ? (tooltipTextObject.implicitWidth + 2 * root.horizontalPadding) : 0
        implicitHeight: shown
            ? (tooltipTextObject.implicitHeight + 2 * root.verticalPadding) : 0
        clip: true

        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        StyledText {
            id: tooltipTextObject
            anchors.centerIn: parent
            text: root.text
            font.pixelSize: Theme.fs(Tokens.tooltipFontSize)
            font.hintingPreference: Font.PreferNoHinting
            color: Theme.c.colOnTooltip
            wrapMode: Text.Wrap
        }
    }
}
