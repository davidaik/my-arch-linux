import QtQuick
import "Tokens.js" as Tokens
import "MaterialShapes.js" as MaterialShapes

// Material 3 shape — dots-hyprland MaterialShape (D-219). Draws one of the 35
// Material shape presets on a Canvas using the shared geometry module
// (approximate outlines, see MaterialShapes.js / D-219).
Item {
    id: root

    enum Shape {
        Circle,
        Square,
        Slanted,
        Arch,
        Fan,
        Arrow,
        SemiCircle,
        Oval,
        Pill,
        Triangle,
        Diamond,
        ClamShell,
        Pentagon,
        Gem,
        Sunny,
        VerySunny,
        Cookie4Sided,
        Cookie6Sided,
        Cookie7Sided,
        Cookie9Sided,
        Cookie12Sided,
        Ghostish,
        Clover4Leaf,
        Clover8Leaf,
        Burst,
        SoftBurst,
        Boom,
        SoftBoom,
        Flower,
        Puffy,
        PuffyDiamond,
        PixelCircle,
        PixelTriangle,
        Bun,
        Heart
    }

    property var shape: MaterialShape.Shape.Circle
    property double implicitSize: 100
    property color color: Theme.c.colPrimaryContainer
    property real rounding: 0.12

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    readonly property string shapeName: {
        switch (root.shape) {
        case MaterialShape.Shape.Circle: return "Circle"
        case MaterialShape.Shape.Square: return "Square"
        case MaterialShape.Shape.Slanted: return "Slanted"
        case MaterialShape.Shape.Arch: return "Arch"
        case MaterialShape.Shape.Fan: return "Fan"
        case MaterialShape.Shape.Arrow: return "Arrow"
        case MaterialShape.Shape.SemiCircle: return "SemiCircle"
        case MaterialShape.Shape.Oval: return "Oval"
        case MaterialShape.Shape.Pill: return "Pill"
        case MaterialShape.Shape.Triangle: return "Triangle"
        case MaterialShape.Shape.Diamond: return "Diamond"
        case MaterialShape.Shape.ClamShell: return "ClamShell"
        case MaterialShape.Shape.Pentagon: return "Pentagon"
        case MaterialShape.Shape.Gem: return "Gem"
        case MaterialShape.Shape.Sunny: return "Sunny"
        case MaterialShape.Shape.VerySunny: return "VerySunny"
        case MaterialShape.Shape.Cookie4Sided: return "Cookie4Sided"
        case MaterialShape.Shape.Cookie6Sided: return "Cookie6Sided"
        case MaterialShape.Shape.Cookie7Sided: return "Cookie7Sided"
        case MaterialShape.Shape.Cookie9Sided: return "Cookie9Sided"
        case MaterialShape.Shape.Cookie12Sided: return "Cookie12Sided"
        case MaterialShape.Shape.Ghostish: return "Ghostish"
        case MaterialShape.Shape.Clover4Leaf: return "Clover4Leaf"
        case MaterialShape.Shape.Clover8Leaf: return "Clover8Leaf"
        case MaterialShape.Shape.Burst: return "Burst"
        case MaterialShape.Shape.SoftBurst: return "SoftBurst"
        case MaterialShape.Shape.Boom: return "Boom"
        case MaterialShape.Shape.SoftBoom: return "SoftBoom"
        case MaterialShape.Shape.Flower: return "Flower"
        case MaterialShape.Shape.Puffy: return "Puffy"
        case MaterialShape.Shape.PuffyDiamond: return "PuffyDiamond"
        case MaterialShape.Shape.PixelCircle: return "PixelCircle"
        case MaterialShape.Shape.PixelTriangle: return "PixelTriangle"
        case MaterialShape.Shape.Bun: return "Bun"
        case MaterialShape.Shape.Heart: return "Heart"
        default: return "Circle"
        }
    }

    onShapeNameChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0)
                return
            MaterialShapes.drawShape(ctx, root.shapeName, width, height,
                root.color, root.rounding)
        }
    }
}
