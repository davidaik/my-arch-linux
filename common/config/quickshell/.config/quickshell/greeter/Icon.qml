import QtQuick
import "../shared/Tokens.js" as Tokens

// Material Symbols Rounded glyph by ligature name (D-24). Decorative only —
// never takes focus or pointer events.
Text {
    id: icon

    property string name: ""
    property int size: Tokens.iconSize

    text: name
    font.family: Tokens.fontIcon
    font.pixelSize: size
    color: Tokens.colOnLayer0
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
