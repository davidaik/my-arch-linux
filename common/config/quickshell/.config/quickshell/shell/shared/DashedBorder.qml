import QtQuick
import "Tokens.js" as Tokens

// Dashed outline — dots-hyprland DashedBorder (D-219).
Canvas {
    id: root

    property color color: Theme.c.colOnLayer0
    property int dashLength: 6
    property int gapLength: 4
    property int borderWidth: Tokens.borderWidth

    onDashLengthChanged: requestPaint()
    onGapLengthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.save()
        ctx.strokeStyle = root.color
        ctx.lineWidth = root.borderWidth
        if (root.gapLength > 0)
            ctx.setLineDash([root.dashLength, root.gapLength])
        ctx.strokeRect(root.borderWidth / 2, root.borderWidth / 2,
            width - root.borderWidth, height - root.borderWidth)
        ctx.restore()
    }
}
