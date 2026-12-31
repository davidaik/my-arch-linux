import QtQuick
import "Tokens.js" as Tokens

// Animated sine wave line — dots-hyprland WavyLine (D-219). Used by the wavy
// progress-bar and slider configurations.
Canvas {
    id: root

    property real amplitudeMultiplier: 0.5
    property real frequency: 6
    property color color: Theme.c.colPrimary
    property real lineWidth: 4
    property real fullLength: width

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        var amplitude = root.lineWidth * root.amplitudeMultiplier
        var phase = Date.now() / 400.0
        var centerY = height / 2

        ctx.strokeStyle = root.color
        ctx.lineWidth = root.lineWidth
        ctx.lineCap = "round"
        ctx.beginPath()
        for (var x = ctx.lineWidth / 2; x <= root.width - ctx.lineWidth / 2;
             x += 1) {
            var waveY = centerY + amplitude * Math.sin(
                root.frequency * 2 * Math.PI * x / Math.max(1, root.fullLength)
                + phase)
            if (x === ctx.lineWidth / 2)
                ctx.moveTo(x, waveY)
            else
                ctx.lineTo(x, waveY)
        }
        ctx.stroke()
    }
}
