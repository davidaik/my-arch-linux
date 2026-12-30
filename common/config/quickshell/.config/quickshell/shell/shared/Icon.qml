import QtQuick
import "Tokens.js" as Tokens

// Material Symbols Rounded glyph by ligature name (D-24, D-170). Decorative
// only — never takes focus or pointer events. Colour defaults to the layer-0
// content token; callers override with Theme.c.* colours. `fill` drives the
// FILL axis (0 outline … 1 filled) and `size` drives opsz, matching the
// dots-hyprland MaterialSymbol widget.
Text {
    id: icon

    property string name: ""
    property real size: Tokens.iconSize
    property real fill: 0
    // Explicit font weight; -1 keeps the default fill-derived weight (dots
    // MaterialSymbol: hovered icons go DemiBold without being filled).
    property real weight: -1

    text: name
    renderType: Text.NativeRendering
    font {
        family: Tokens.fontIcon
        pixelSize: icon.size
        weight: icon.weight >= 0
            ? icon.weight : Font.Normal + (Font.DemiBold - Font.Normal) * icon.fill
        hintingPreference: Font.PreferNoHinting
        variableAxes: ({
            "FILL": icon.fill,
            "opsz": icon.size
        })
    }
    color: Theme.c.colOnLayer0
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
