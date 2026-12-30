.pragma library

// Minimal rounded-polygon Canvas path helpers for the background widgets
// (D-201). dots-hyprland uses the rounded-polygon-qmljs submodule for
// MaterialCookie / MaterialShape; that submodule is not vendored here, so the
// two shapes the Background tab needs — the rounded cookie-star (CookieClock)
// and the rounded pentagon (date bubble) — are generated directly on a Canvas
// with the same star/pentagon geometry and rounded corner treatment.

function traceRoundedPolygon(ctx, points, rounding) {
    var n = points.length
    if (n < 3)
        return
    ctx.beginPath()
    var first = true
    for (var i = 0; i < n; i++) {
        var a = points[(i - 1 + n) % n]
        var b = points[i]
        var c = points[(i + 1) % n]
        var ux = a.x - b.x
        var uy = a.y - b.y
        var ul = Math.sqrt(ux * ux + uy * uy)
        var vx = c.x - b.x
        var vy = c.y - b.y
        var vl = Math.sqrt(vx * vx + vy * vy)
        if (ul <= 0.0001 || vl <= 0.0001) {
            if (first) {
                ctx.moveTo(b.x, b.y)
                first = false
            } else {
                ctx.lineTo(b.x, b.y)
            }
            continue
        }
        ux /= ul
        uy /= ul
        vx /= vl
        vy /= vl
        var dot = Math.max(-1, Math.min(1, ux * vx + uy * vy))
        var angle = Math.acos(dot)
        var d = 0
        if (angle > 0.0001 && rounding > 0)
            d = rounding / Math.tan(angle / 2)
        var maxD = 0.45 * Math.min(ul, vl)
        if (d > maxD)
            d = maxD
        var p1x = b.x + ux * d
        var p1y = b.y + uy * d
        var p2x = b.x + vx * d
        var p2y = b.y + vy * d
        if (first) {
            ctx.moveTo(p1x, p1y)
            first = false
        } else {
            ctx.lineTo(p1x, p1y)
        }
        if (d > 0)
            ctx.quadraticCurveTo(b.x, b.y, p2x, p2y)
        else {
            ctx.lineTo(b.x, b.y)
            ctx.lineTo(p2x, p2y)
        }
    }
    ctx.closePath()
}

// Rounded star: `sides` outer points at `radius`, alternating with inner
// points at `radius * innerRatio`. `rounding` is the corner radius in the same
// units as `radius` (dots MaterialCookie: (sides < 17 ? 1.5 : 1.1) / sides).
function fillStar(ctx, cx, cy, radius, sides, innerRatio, rounding, color, rotationDeg) {
    var n = Math.max(0, Math.floor(sides))
    ctx.fillStyle = color
    if (n <= 1) {
        ctx.beginPath()
        ctx.arc(cx, cy, radius, 0, Math.PI * 2)
        ctx.fill()
        return
    }
    var pts = []
    var total = n * 2
    var rot = (rotationDeg === undefined ? -90 : rotationDeg) * Math.PI / 180
    for (var i = 0; i < total; i++) {
        var r = (i % 2 === 0) ? radius : radius * innerRatio
        var ang = rot + i * Math.PI / n
        pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r })
    }
    traceRoundedPolygon(ctx, pts, rounding)
    ctx.fill()
}

function fillRegularPolygon(ctx, cx, cy, radius, sides, rounding, color, rotationDeg) {
    var n = Math.max(3, Math.floor(sides))
    var pts = []
    var rot = (rotationDeg === undefined ? -90 : rotationDeg) * Math.PI / 180
    for (var i = 0; i < n; i++) {
        var ang = rot + i * 2 * Math.PI / n
        pts.push({ x: cx + Math.cos(ang) * radius, y: cy + Math.sin(ang) * radius })
    }
    ctx.fillStyle = color
    traceRoundedPolygon(ctx, pts, rounding)
    ctx.fill()
}
