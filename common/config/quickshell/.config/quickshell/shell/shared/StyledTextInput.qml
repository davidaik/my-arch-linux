import QtQuick
import "Tokens.js" as Tokens

// Text input colours/fonts — dots-hyprland StyledTextInput (D-219).
// No visual layout; callers place it inside their own surface.
TextInput {
    color: Theme.c.colOnLayer1
    renderType: Text.NativeRendering
    selectedTextColor: Theme.c.m3onSecondaryContainer
    selectionColor: Theme.c.colSecondaryContainer
    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.weight: Tokens.weightBody
    font.hintingPreference: Font.PreferFullHinting
    font.variableAxes: ({ "wght": Tokens.weightBody, "wdth": 100 })
}
