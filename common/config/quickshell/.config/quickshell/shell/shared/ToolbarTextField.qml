import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "Tokens.js" as Tokens

// Pill text field for toolbars — dots-hyprland ToolbarTextField (D-219).
TextField {
    id: root

    property alias colBackground: background.color

    Layout.fillHeight: true
    implicitWidth: 200
    padding: 10

    placeholderTextColor: Theme.c.colSubtext
    color: Theme.c.colOnLayer1
    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.weight: Tokens.weightBody
    font.hintingPreference: Font.PreferFullHinting
    font.variableAxes: ({ "wght": Tokens.weightBody, "wdth": 100 })
    renderType: Text.NativeRendering
    selectedTextColor: Theme.c.colOnSecondaryContainer
    selectionColor: Theme.c.colSecondaryContainer

    background: Rectangle {
        id: background
        color: Theme.c.colLayer1
        radius: Tokens.radiusFull
    }
}
