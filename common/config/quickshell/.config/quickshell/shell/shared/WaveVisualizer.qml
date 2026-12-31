import QtQuick
import QtQuick.Effects
import "Tokens.js" as Tokens

// Wave visualizer — dots-hyprland WaveVisualizer (D-219). Fills a smoothed,
// slightly blurred area under the audio spectrum points.
Canvas {
    id: root

    property list<var> points
    property list<var> smoothPoints
    property real maxVisualizerValue: 1000
    property int smoothing: 2
    property bool live: true
    property color color: Theme.c.m3primary

    onPointsChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        var pts = root.points || []
        var maxVal = root.maxVisualizerValue || 1
        var h = height
        var w = width
        var n = pts.length
        if (n < 2)
            return

        var smoothWindow = root.smoothing
        var smoothed = []
        for (var i = 0; i < n; ++i) {
            var sum = 0
            var count = 0
            for (var j = -smoothWindow; j <= smoothWindow; ++j) {
                var idx = Math.max(0, Math.min(n - 1, i + j))
                sum += pts[idx]
                count++
            }
            smoothed.push(sum / count)
        }
        if (!root.live)
            smoothed.fill(0)
        root.smoothPoints = smoothed

        ctx.beginPath()
        ctx.moveTo(0, h)
        for (var k = 0; k < n; ++k) {
            var x = k * w / (n - 1)
            var y = h - (smoothed[k] / maxVal) * h
            ctx.lineTo(x, y)
        }
        ctx.lineTo(w, h)
        ctx.closePath()

        ctx.fillStyle = Tokens.withAlpha(root.color, 0.15)
        ctx.fill()
    }

    layer.enabled: true
    layer.effect: MultiEffect {
        source: root
        saturation: 0.2
        blurEnabled: true
        blurMax: 7
        blur: 1
    }
}
