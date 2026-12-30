import QtQuick
import "shared"
import "BackgroundShapes.js" as Shapes

// Rounded cookie star for the cookie clock (D-201; dots MaterialCookie without
// the rounded-polygon-qmljs submodule): a Canvas star polygon with rounded
// corners; sides 0/1 draw the circle.
Item {
    id: root

    property int sides: 12
    property real implicitSize: 100
    property string color: Theme.c.colPrimaryContainer

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    onSidesChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0)
                return
            var size = Math.min(width, height)
            var radius = size / 2 - 2
            var rounding = (root.sides < 17 ? 1.5 : 1.1) / Math.max(root.sides, 1) * radius
            Shapes.fillStar(ctx, width / 2, height / 2, radius, root.sides, 0.8,
                rounding, root.color, -90)
        }
    }
}
