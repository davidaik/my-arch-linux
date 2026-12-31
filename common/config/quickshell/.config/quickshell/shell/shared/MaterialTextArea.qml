import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material 3 filled text area — dots-hyprland MaterialTextArea (D-219).
// Same direct token drawing as MaterialTextField (see there).
TextArea {
    id: root

    renderType: Text.QtRendering
    selectedTextColor: Theme.c.m3onSecondaryContainer
    selectionColor: Theme.c.colSecondaryContainer
    placeholderTextColor: Theme.c.m3outline
    color: Theme.c.m3onSurface
    wrapMode: TextEdit.Wrap

    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.weight: Tokens.weightBody
    font.hintingPreference: Font.PreferFullHinting
    font.variableAxes: ({ "wght": Tokens.weightBody, "wdth": 100 })

    background: Rectangle {
        implicitHeight: 56
        color: Theme.c.m3surface
        topLeftRadius: 4
        topRightRadius: 4

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: root.activeFocus ? Theme.c.m3primary
                : root.hovered ? Theme.c.m3outline : Theme.c.m3outlineVariant

            Behavior on color {
                ColorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
        }
    }
}
