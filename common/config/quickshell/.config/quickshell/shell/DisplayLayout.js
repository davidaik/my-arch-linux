.pragma library

// Layout rules of the display arrangement (DISP-3, D-329). Displays are
// { name, x, y, w, h } in Hyprland layout coordinates. In a settled layout no
// two displays overlap and each one shares part of an edge with another, so
// the pointer can reach all of them.

function overlaps(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
}

function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value))
}

// Places for an edge of length `size` along an edge at `start`: where it is,
// and with the starts, centres or ends in line.
function slides(wanted, size, start, length) {
    // Shared edge that always stays, so the pointer can cross.
    var shared = Math.floor(Math.min(size, length) / 4)
    return [clamp(wanted, start - size + shared, start + length - shared),
        start, start + (length - size) / 2, start + length - size]
}

// Nearest free place for `rect` at the edge of one of `others`. Places that
// line up with a neighbour win when that is at most `magnet` along the edge.
function snap(rect, others, magnet) {
    var best = null
    var bestScore = Infinity
    // `slid` is the way along the edge to a lined up place, or -1.
    function consider(x, y, slid) {
        var place = { name: rect.name, x: Math.round(x), y: Math.round(y), w: rect.w, h: rect.h }
        if (others.some(other => overlaps(place, other)))
            return
        var distance = Math.hypot(place.x - rect.x, place.y - rect.y)
        var score = slid >= 0 && slid <= magnet ? distance - magnet : distance
        if (score < bestScore) {
            best = place
            bestScore = score
        }
    }
    others.forEach(other => {
        slides(rect.y, rect.h, other.y, other.h).forEach((y, i) => {
            var slid = i > 0 ? Math.abs(y - rect.y) : -1
            consider(other.x - rect.w, y, slid)
            consider(other.x + other.w, y, slid)
        })
        slides(rect.x, rect.w, other.x, other.w).forEach((x, i) => {
            var slid = i > 0 ? Math.abs(x - rect.x) : -1
            consider(x, other.y - rect.h, slid)
            consider(x, other.y + other.h, slid)
        })
    })
    return best || rect
}

// Closes gaps and removes overlaps: `first` stays where it is and the others
// join one by one, nearest first. Displays that already fit do not move.
function settle(rects, first) {
    var left = rects.slice()
    var start = Math.max(0, left.findIndex(rect => rect.name === first))
    var placed = left.splice(start, 1)
    while (left.length > 0) {
        var next = null
        left.forEach((rect, index) => {
            var place = snap(rect, placed, 0)
            var distance = Math.hypot(place.x - rect.x, place.y - rect.y)
            if (!next || distance < next.distance)
                next = { index: index, place: place, distance: distance }
        })
        left.splice(next.index, 1)
        placed.push(next.place)
    }
    return placed
}

// Moves the whole layout so that `anchor` is at 0,0 (D-66), or the top left
// corner of the layout when there is no such display.
function anchored(rects, anchor) {
    var origin = rects.find(rect => rect.name === anchor)
        || { x: Math.min(...rects.map(rect => rect.x)), y: Math.min(...rects.map(rect => rect.y)) }
    return rects.map(rect => ({ name: rect.name, x: rect.x - origin.x, y: rect.y - origin.y,
        w: rect.w, h: rect.h }))
}

// The layout after `name` was dropped at x, y.
function moved(rects, name, x, y, magnet) {
    var others = rects.filter(rect => rect.name !== name)
    var rect = rects.find(item => item.name === name)
    if (!rect || others.length === 0)
        return rects
    var place = snap({ name: name, x: x, y: y, w: rect.w, h: rect.h }, others, magnet)
    return settle(others.concat([place]), name)
}

function samePlaces(a, b) {
    return a.length === b.length && a.every(rect => {
        var other = b.find(item => item.name === rect.name)
        return !!other && other.x === rect.x && other.y === rect.y
    })
}
