import QtQuick
import "Tokens.js" as Tokens

// Shared Material Symbols Rounded glyph — dots-hyprland MaterialSymbol
// (D-219, DESIGN-8, D-186). Sibling of our earlier `Icon` primitive; accepts
// the dots API (`text`, `iconSize`, `fill`, `animateChange`).
StyledText {
    id: root

    property real iconSize: Tokens.fontSizeSmall
    property real fill: 0
    // Reduced precision avoids repeated font remaps while animating (dots).
    readonly property real truncatedFill: Number(fill.toFixed(1))


    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    color: Theme.c.m3onBackground

    font.family: Tokens.fontIcon
    font.pixelSize: Theme.fs(iconSize)
    font.weight: Font.Normal + (Font.DemiBold - Font.Normal) * truncatedFill
    font.hintingPreference: Font.PreferNoHinting
    font.variableAxes: ({
        "FILL": truncatedFill,
        "opsz": iconSize
    })

    Behavior on fill {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
}
