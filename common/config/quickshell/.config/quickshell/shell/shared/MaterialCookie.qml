import QtQuick
import "Tokens.js" as Tokens
import "MaterialShapes.js" as MaterialShapes

// Rounded cookie star — dots-hyprland MaterialCookie (D-201, D-219).
// sides 0/1 draw the circle; 4/6/7/9/12 use the Material cookie shapes; any
// other count is a rounded star with the dots corner-rounding ratio.
Item {
    id: root

    property int sides: 12
    property int implicitSize: 100
    property color color: Theme.c.colPrimaryContainer

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    onSidesChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0)
                return
            var size = Math.min(width, height)
            var cx = width / 2
            var cy = height / 2
            var radius = size / 2 - 2
            var rounding = (root.sides < 17 ? 1.5 : 1.1)
                / Math.max(root.sides, 1) * radius
            if (root.sides <= 1) {
                MaterialShapes.fillCircle(ctx, cx, cy, radius, root.color)
                return
            }
            MaterialShapes.fillStar(ctx, cx, cy, radius, root.sides, 0.8,
                rounding, root.color, -90)
        }
    }
}
