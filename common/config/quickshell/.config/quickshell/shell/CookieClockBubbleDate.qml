import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens
import "shared/MaterialShapes.js" as Shapes

// Cookie clock date bubble (dots BubbleDate, D-201): a rounded pentagon for the
// day of the month and a pill (circle) for the month.
Item {
    id: root

    property bool isMonth: false
    property real targetSize: 0
    property string label: ""
    property string fillColor: root.isMonth
        ? Theme.c.colSecondaryContainer : Theme.c.colTertiaryContainer
    property string labelColor: root.isMonth
        ? Theme.c.colOnSecondaryContainer : Theme.c.colOnTertiaryContainer

    implicitWidth: targetSize
    implicitHeight: targetSize

    onTargetSizeChanged: canvas.requestPaint()
    onFillColorChanged: canvas.requestPaint()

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
            if (root.isMonth) {
                ctx.fillStyle = root.fillColor
                ctx.beginPath()
                ctx.arc(width / 2, height / 2, size / 2, 0, Math.PI * 2)
                ctx.fill()
            } else {
                Shapes.fillRegularPolygon(ctx, width / 2, height / 2,
                    size / 2 * 0.96, 5, size * 0.07, root.fillColor, -90)
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.label
        color: root.labelColor
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        font {
            family: Tokens.fontExpressive
            pixelSize: Theme.fs(30)
            weight: Font.Black
        }
    }
}
