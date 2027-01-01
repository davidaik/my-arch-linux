.pragma library

// Material shapes geometry — own Canvas path helpers for the shared shape
// widgets (MaterialShape, MaterialCookie; D-201, D-219). dots-hyprland uses
// the rounded-polygon-qmljs submodule (not vendored here); this module
// builds equivalent point lists and rounded corners directly on Canvas.
//
// Every `draw*` function takes a Canvas 2D context, the drawing box (w, h),
// a fill colour and a 0..1 corner rounding factor, and fills the shape
// centred in the box. Shapes are close approximations of the Material 3
// shape set (documented in D-219).

function toRadians(deg) {
    return deg * Math.PI / 180
}

function traceRoundedPolygon(ctx, pts, rounding) {
    var n = pts.length
    if (n < 3)
        return
    ctx.beginPath()
    var first = true
    for (var i = 0; i < n; i++) {
        var a = pts[(i - 1 + n) % n]
        var b = pts[i]
        var c = pts[(i + 1) % n]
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

function regularPoints(cx, cy, radius, sides, rotationDeg) {
    var pts = []
    var rotation = toRadians(rotationDeg === undefined ? -90 : rotationDeg)
    var n = Math.max(3, Math.floor(sides))
    for (var i = 0; i < n; i++) {
        var ang = rotation + i * 2 * Math.PI / n
        pts.push({ x: cx + Math.cos(ang) * radius, y: cy + Math.sin(ang) * radius })
    }
    return pts
}

function starPoints(cx, cy, radius, points, innerRatio, rotationDeg) {
    var pts = []
    var rotation = toRadians(rotationDeg === undefined ? -90 : rotationDeg)
    var n = Math.max(2, Math.floor(points))
    for (var i = 0; i < n * 2; i++) {
        var r = (i % 2 === 0) ? radius : radius * innerRatio
        var ang = rotation + i * Math.PI / n
        pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r })
    }
    return pts
}

function fillPoints(ctx, pts, rounding, color) {
    ctx.fillStyle = color
    traceRoundedPolygon(ctx, pts, rounding)
    ctx.fill()
}

function fillCircle(ctx, cx, cy, r, color) {
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.arc(cx, cy, r, 0, Math.PI * 2)
    ctx.fill()
}

function fillEllipse(ctx, cx, cy, rx, ry, color) {
    ctx.fillStyle = color
    ctx.beginPath()
    // The QML Canvas takes the bounding box here, unlike the HTML one.
    ctx.ellipse(cx - rx, cy - ry, rx * 2, ry * 2)
    ctx.fill()
}

function fillRoundedRect(ctx, x, y, w, h, r, color) {
    var radius = Math.min(r, w / 2, h / 2)
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.moveTo(x + radius, y)
    ctx.lineTo(x + w - radius, y)
    ctx.quadraticCurveTo(x + w, y, x + w, y + radius)
    ctx.lineTo(x + w, y + h - radius)
    ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h)
    ctx.lineTo(x + radius, y + h)
    ctx.quadraticCurveTo(x, y + h, x, y + h - radius)
    ctx.lineTo(x, y + radius)
    ctx.quadraticCurveTo(x, y, x + radius, y)
    ctx.closePath()
    ctx.fill()
}

// Half/half circular fan wedges.
function arcPoints(cx, cy, r, startDeg, endDeg, steps) {
    var pts = []
    var n = Math.max(2, steps || 24)
    for (var i = 0; i <= n; i++) {
        var ang = toRadians(startDeg + (endDeg - startDeg) * i / n)
        pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r })
    }
    return pts
}

function drawShape(ctx, shapeName, w, h, color, roundingFactor) {
    var cx = w / 2
    var cy = h / 2
    var r = Math.min(w, h) / 2
    var rounding = (roundingFactor === undefined ? 0.12 : roundingFactor) * r

    switch (shapeName) {
    case "Circle":
    case "Oval":
        fillEllipse(ctx, cx, cy, r, shapeName === "Oval" ? r * 0.72 : r, color)
        return
    case "Square":
        fillPoints(ctx, regularPoints(cx, cy, r * 0.9, 4, -45), rounding, color)
        return
    case "Slanted":
        fillPoints(ctx, [
            { x: cx - r * 0.55, y: cy - r * 0.7 },
            { x: cx + r * 0.75, y: cy - r * 0.7 },
            { x: cx + r * 0.55, y: cy + r * 0.7 },
            { x: cx - r * 0.75, y: cy + r * 0.7 }
        ], rounding, color)
        return
    case "Arch":
        ctx.fillStyle = color
        ctx.beginPath()
        ctx.moveTo(cx - r * 0.8, cy + r * 0.85)
        ctx.lineTo(cx - r * 0.8, cy - r * 0.1)
        ctx.arcTo(cx - r * 0.8, cy - r * 0.9, cx, cy - r * 0.9, r * 0.8)
        ctx.arcTo(cx + r * 0.8, cy - r * 0.9, cx + r * 0.8, cy - r * 0.1, r * 0.8)
        ctx.lineTo(cx + r * 0.8, cy + r * 0.85)
        ctx.closePath()
        ctx.fill()
        return
    case "Fan":
        fillPoints(ctx, [{ x: cx, y: cy + r * 0.8 }].concat(
            arcPoints(cx, cy + r * 0.8, r * 1.6, -135, -45, 16)), rounding, color)
        return
    case "Arrow":
        fillPoints(ctx, [
            { x: cx - r * 0.45, y: cy - r * 0.85 },
            { x: cx + r * 0.9, y: cy },
            { x: cx - r * 0.45, y: cy + r * 0.85 },
            { x: cx - r * 0.45, y: cy + r * 0.25 },
            { x: cx - r * 0.85, y: cy + r * 0.25 },
            { x: cx - r * 0.85, y: cy - r * 0.25 },
            { x: cx - r * 0.45, y: cy - r * 0.25 }
        ], rounding, color)
        return
    case "SemiCircle":
        fillPoints(ctx, [{ x: cx - r * 0.9, y: cy + r * 0.7 }].concat(
            arcPoints(cx, cy + r * 0.7, r * 1.7, -150, -30, 16)), rounding, color)
        return
    case "Pill":
        fillRoundedRect(ctx, cx - r * 0.95, cy - r * 0.5, r * 1.9, r * 1.0, r * 0.5, color)
        return
    case "Triangle":
        fillPoints(ctx, regularPoints(cx, cy + r * 0.15, r, 3), rounding, color)
        return
    case "Diamond":
        fillPoints(ctx, regularPoints(cx, cy, r * 0.95, 4), rounding, color)
        return
    case "ClamShell":
        fillPoints(ctx, [{ x: cx, y: cy - r * 0.85 }].concat(
            arcPoints(cx, cy - r * 0.1, r * 1.25, 15, 165, 18)), rounding, color)
        return
    case "Pentagon":
        fillPoints(ctx, regularPoints(cx, cy + r * 0.1, r, 5), rounding, color)
        return
    case "Gem":
        fillPoints(ctx, [
            { x: cx - r * 0.55, y: cy - r * 0.7 },
            { x: cx + r * 0.55, y: cy - r * 0.7 },
            { x: cx + r * 0.95, y: cy },
            { x: cx, y: cy + r * 0.85 },
            { x: cx - r * 0.95, y: cy }
        ], rounding, color)
        return
    case "Sunny":
        fillPoints(ctx, starPoints(cx, cy, r, 8, 0.8), rounding, color)
        return
    case "VerySunny":
        fillPoints(ctx, starPoints(cx, cy, r, 12, 0.86), rounding, color)
        return
    case "Cookie4Sided":
        fillPoints(ctx, starPoints(cx, cy, r, 4, 0.8), rounding, color)
        return
    case "Cookie6Sided":
        fillPoints(ctx, starPoints(cx, cy, r, 6, 0.8), rounding, color)
        return
    case "Cookie7Sided":
        fillPoints(ctx, starPoints(cx, cy, r, 7, 0.8), rounding, color)
        return
    case "Cookie9Sided":
        fillPoints(ctx, starPoints(cx, cy, r, 9, 0.8), rounding, color)
        return
    case "Cookie12Sided":
        fillPoints(ctx, starPoints(cx, cy, r, 12, 0.8), rounding, color)
        return
    case "Ghostish":
        fillPoints(ctx, arcPoints(cx, cy + r * 0.5, r * 0.9, 180, 360, 16).concat(
            [{ x: cx + r * 0.9, y: cy + r * 0.75 },
             { x: cx + r * 0.45, y: cy + r * 0.6 },
             { x: cx, y: cy + r * 0.85 },
             { x: cx - r * 0.45, y: cy + r * 0.6 },
             { x: cx - r * 0.9, y: cy + r * 0.75 }]), rounding, color)
        return
    case "Clover4Leaf":
        for (var i4 = 0; i4 < 4; i4++) {
            var a4 = toRadians(45 + i4 * 90)
            fillCircle(ctx, cx + Math.cos(a4) * r * 0.42,
                cy + Math.sin(a4) * r * 0.42, r * 0.5, color)
        }
        fillCircle(ctx, cx, cy, r * 0.5, color)
        return
    case "Clover8Leaf":
        for (var i8 = 0; i8 < 8; i8++) {
            var a8 = toRadians(i8 * 45)
            fillCircle(ctx, cx + Math.cos(a8) * r * 0.5,
                cy + Math.sin(a8) * r * 0.5, r * 0.34, color)
        }
        fillCircle(ctx, cx, cy, r * 0.5, color)
        return
    case "Burst":
        fillPoints(ctx, starPoints(cx, cy, r, 10, 0.58), rounding * 0.5, color)
        return
    case "SoftBurst":
        fillPoints(ctx, starPoints(cx, cy, r, 10, 0.72), rounding * 1.4, color)
        return
    case "Boom":
        fillPoints(ctx, starPoints(cx, cy, r, 12, 0.52), rounding * 0.5, color)
        return
    case "SoftBoom":
        fillPoints(ctx, starPoints(cx, cy, r, 12, 0.7), rounding * 1.4, color)
        return
    case "Flower":
        for (var f = 0; f < 6; f++) {
            var af = toRadians(f * 60)
            fillCircle(ctx, cx + Math.cos(af) * r * 0.5,
                cy + Math.sin(af) * r * 0.5, r * 0.42, color)
        }
        fillCircle(ctx, cx, cy, r * 0.5, color)
        return
    case "Puffy":
        fillRoundedRect(ctx, cx - r * 0.85, cy - r * 0.85, r * 1.7, r * 1.7,
            r * 0.55, color)
        return
    case "PuffyDiamond":
        fillPoints(ctx, regularPoints(cx, cy, r * 0.95, 4),
            r * 0.5, color)
        return
    case "PixelCircle": {
        var steps = 6
        ctx.fillStyle = color
        for (var py = 0; py < steps; py++) {
            for (var px = 0; px < steps; px++) {
                var nx = (px + 0.5) / steps * 2 - 1
                var ny = (py + 0.5) / steps * 2 - 1
                if (nx * nx + ny * ny <= 0.92) {
                    var cell = Math.min(w, h) / steps
                    ctx.fillRect(cx - cell * steps / 2 + px * cell,
                        cy - cell * steps / 2 + py * cell, cell, cell)
                }
            }
        }
        return
    }
    case "PixelTriangle": {
        var tsteps = 6
        ctx.fillStyle = color
        for (var ty = 0; ty < tsteps; ty++) {
            for (var tx = 0; tx <= ty; tx++) {
                var cellT = Math.min(w, h) / tsteps
                ctx.fillRect(cx - (ty + 1) * cellT / 2 + tx * cellT,
                    cy - cellT * tsteps / 2 + ty * cellT, cellT, cellT)
            }
        }
        return
    }
    case "Bun":
        fillCircle(ctx, cx, cy - r * 0.15, r * 0.78, color)
        fillRoundedRect(ctx, cx - r * 0.88, cy - r * 0.25, r * 1.76,
            r * 0.95, r * 0.4, color)
        return
    case "Heart":
        ctx.fillStyle = color
        ctx.beginPath()
        ctx.moveTo(cx, cy + r * 0.85)
        ctx.bezierCurveTo(cx - r * 2.1, cy - r * 0.25, cx - r * 0.85,
            cy - r * 1.35, cx, cy - r * 0.35)
        ctx.bezierCurveTo(cx + r * 0.85, cy - r * 1.35, cx + r * 2.1,
            cy - r * 0.25, cx, cy + r * 0.85)
        ctx.closePath()
        ctx.fill()
        return
    default:
        fillCircle(ctx, cx, cy, r, color)
        return
    }
}

// Legacy helpers kept for the background widgets (D-201): rounded star and
// regular polygon fills used by ShapeCookie/BackgroundShapes callers.
function fillStar(ctx, cx, cy, radius, sides, innerRatio, rounding, color, rotationDeg) {
    fillPoints(ctx, starPoints(cx, cy, radius, sides, innerRatio, rotationDeg),
        rounding, color)
}

function fillRegularPolygon(ctx, cx, cy, radius, sides, rounding, color, rotationDeg) {
    fillPoints(ctx, regularPoints(cx, cy, radius, sides, rotationDeg),
        rounding, color)
}

// --- SVG output (D-304) ---
// Same outlines as drawShape, as an SVG data URI with the colour baked in.
// Image caches by URL and size, so every item with the same shape, colour and
// size shares one bitmap, where a Canvas paints and keeps its own.

var svgBox = 100
var svgPaths = {}

// Records the 2D context calls of a shape as SVG path data. Covers outlines
// made of lines, quadratic curves and full circles (the Files shapes, cookies,
// stars, polygons, clovers, flower); arcTo, ellipse, fillRect and
// bezierCurveTo shapes are not supported.
function svgPath(shapeName, rounding) {
    var key = shapeName + "/" + rounding
    if (svgPaths[key] !== undefined)
        return svgPaths[key]
    var d = ""
    function pt(x, y) { return x.toFixed(2) + " " + y.toFixed(2) }
    drawShape({
        beginPath: function() {},
        moveTo: function(x, y) { d += "M" + pt(x, y) },
        lineTo: function(x, y) { d += "L" + pt(x, y) },
        quadraticCurveTo: function(cx, cy, x, y) { d += "Q" + pt(cx, cy) + " " + pt(x, y) },
        arc: function(cx, cy, r) {
            var half = "A" + pt(r, r) + " 0 1 1 "
            d += "M" + pt(cx - r, cy) + half + pt(cx + r, cy) + half + pt(cx - r, cy) + "Z"
        },
        closePath: function() { d += "Z" },
        fill: function() {}
    }, shapeName, svgBox, svgBox, "", rounding)
    svgPaths[key] = d
    return d
}

function svgSource(shapeName, color, rounding) {
    function channel(v) { return Math.round(v * 255) }
    var fill = "rgb(" + channel(color.r) + "," + channel(color.g) + "," + channel(color.b) + ")"
    return "data:image/svg+xml," + encodeURIComponent(
        "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " + svgBox + " " + svgBox
        + "'><path fill='" + fill + "' fill-opacity='" + color.a.toFixed(3) + "' d='"
        + svgPath(shapeName, rounding === undefined ? 0.12 : rounding) + "'/></svg>")
}
