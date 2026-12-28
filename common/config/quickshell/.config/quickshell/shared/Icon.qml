import QtQuick
import "Tokens.js" as Tokens

// Material Symbols Rounded glyph by ligature name (D-24). Decorative only —
// never takes focus or pointer events. Colour defaults to the layer-0 content
// token; callers override with Theme.c.* colours.
Text {
    id: icon

    property string name: ""
    property int size: Tokens.iconSize

    text: name
    font.family: Tokens.fontIcon
    font.pixelSize: size
    color: Theme.c.colOnLayer0
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
