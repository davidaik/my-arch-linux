import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material 3 outlined text field — dots-hyprland MaterialTextField (D-219).
// Dots uses the QtQuick Controls Material style; ours draws the same
// outlined field directly from the design tokens so no Qt style dependency is
// needed. Cursor gets the I-beam cursor.
TextField {
    id: root

    renderType: Text.QtRendering
    selectedTextColor: Theme.c.m3onSecondaryContainer
    selectionColor: Theme.c.colSecondaryContainer
    placeholderTextColor: Theme.c.m3outline
    color: Theme.c.m3onSurface
    clip: true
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
        border.width: 1
        border.color: root.activeFocus ? Theme.c.m3primary
            : root.hovered ? Theme.c.m3outline : Theme.c.m3outlineVariant

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
    }
}
