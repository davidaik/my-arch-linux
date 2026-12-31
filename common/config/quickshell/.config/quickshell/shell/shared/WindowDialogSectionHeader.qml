import QtQuick
import "Tokens.js" as Tokens

// Dialog section heading — dots-hyprland WindowDialogSectionHeader (D-219).
StyledText {
    text: "Section"
    font.family: Tokens.fontTitle
    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
    font.weight: Tokens.weightTitle
    font.variableAxes: ({ "wght": Tokens.weightTitle, "wdth": 100 })
}
