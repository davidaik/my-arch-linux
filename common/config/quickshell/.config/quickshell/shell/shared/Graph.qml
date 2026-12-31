import QtQuick
import "Tokens.js" as Tokens

// One-value line graph — dots-hyprland Graph (D-219). `values` are normalized
// 0..1; draws the last `points` samples aligned left or right with a
// translucent fill under the line.
Canvas {
    id: root

    enum Alignment { Left, Right }

    required property list<real> values
    property int points: values.length
    property color color: Theme.c.colPrimary
    property real fillOpacity: 0.5
    property var alignment: Graph.Alignment.Left

    onValuesChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (!root.values || root.values.length < 2)
            return

        var n = root.points
        var dx = width / (n - 1)
        ctx.strokeStyle = root.color
        ctx.fillStyle = Tokens.withAlpha(root.color, root.fillOpacity)
        ctx.lineWidth = 2
        ctx.beginPath()
        for (var i = 0; i < n; ++i) {
            var valueIndex = (root.alignment === Graph.Alignment.Right)
                ? root.values.length - n + i : i
            if (valueIndex < 0 || valueIndex >= root.values.length)
                continue
            var x = i * dx
            var y = height - root.values[valueIndex] * height
            if (i === 0) {
                ctx.moveTo(x, height)
                ctx.lineTo(x, y)
            } else {
                ctx.lineTo(x, y)
            }
        }
        ctx.stroke()
        ctx.lineTo(width, height)
        ctx.fill()
    }
}
