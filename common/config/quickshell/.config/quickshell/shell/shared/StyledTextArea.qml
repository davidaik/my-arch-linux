import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Text area colours/fonts — dots-hyprland StyledTextArea (D-219).
// No visual layout; callers place it inside their own surface.
TextArea {
    renderType: Text.NativeRendering
    selectedTextColor: Theme.c.m3onSecondaryContainer
    selectionColor: Theme.c.colSecondaryContainer
    placeholderTextColor: Theme.c.m3outline
    color: Theme.c.colOnLayer0
    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.weight: Tokens.weightBody
    font.hintingPreference: Font.PreferFullHinting
    font.variableAxes: ({ "wght": Tokens.weightBody, "wdth": 100 })
}
