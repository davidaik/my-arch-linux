import QtQuick
import "Tokens.js" as Tokens

// Dialog title — dots-hyprland WindowDialogTitle (D-182, D-219).
// 22 px title family/weight in colOnSurface, wrapping.
StyledText {
    text: "Dialog Title"
    color: Theme.c.colOnSurface
    wrapMode: Text.Wrap
    font.family: Tokens.fontTitle
    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
    font.weight: Tokens.weightTitle
    font.variableAxes: ({ "wght": Tokens.weightTitle, "wdth": 100 })
}
