import QtQuick
import Quickshell
import "Tokens.js" as Tokens

// Opening and closing motion of a blurred surface that animates itself (D-357):
// it grows out of a point, such as its bar item, and shrinks back into it.
// Hyprland's layer animation is off for these windows (rules.lua): it blurs the
// shadow while closing (D-356), and cannot move towards an item.
//
// Usage in the window:
//     visible: motion.shown
//     HyprlandWindow.opacity: motion.fade
//     mask: isOpen ? null : noInput           (a Region without an item)
//     BackgroundEffect.blurRegion: a Region with the values of motion.drawn(...)
//     MovingItem { motion: motion; ... }      (around the surface and its shadow)
// The window opacity fades the blur too. The opacity of an item would not: below
// ignore_alpha the blur disappears at once. Content that is loaded only while
// open uses `shown`.
Scope {
    id: root

    required property bool open
    // Size of the closed surface, and how far it moves while closing.
    property real closedScale: Tokens.panelClosedScale
    property point travel: Qt.point(0, 0)
    // Point that stays in place while scaling, in window coordinates.
    property point pivot: Qt.point(0, 0)

    readonly property bool shown: open || fade > 0
    // Slides in from the screen edge instead: no size change, and no overshoot,
    // which would show a gap at the edge.
    property bool slide: false

    // 0 closed, 1 open. Reopening continues from the current values.
    property real reveal: 0
    property real fade: 0

    readonly property real scale: slide ? 1 : closedScale + (1 - closedScale) * reveal
    readonly property point shift: Qt.point(travel.x * (1 - reveal), travel.y * (1 - reveal))

    // Where a rectangle of the window is drawn, rounded inwards. A Region does
    // not follow the transforms of its item.
    function drawn(x, y, width, height) {
        const left = Math.ceil(pivot.x + (x - pivot.x) * scale + shift.x)
        const top = Math.ceil(pivot.y + (y - pivot.y) * scale + shift.y)
        const right = Math.floor(pivot.x + (x + width - pivot.x) * scale + shift.x)
        const bottom = Math.floor(pivot.y + (y + height - pivot.y) * scale + shift.y)
        return Qt.rect(left, top, Math.max(0, right - left), Math.max(0, bottom - top))
    }

    function animate() {
        motion.stop()
        revealMotion.to = open ? 1 : 0
        revealMotion.duration = Theme.motion(open
            ? Tokens.durationFastSpatial : Tokens.durationSurfaceExit)
        revealMotion.easing.bezierCurve = open
            ? (slide ? Tokens.curveEmphasizedDecel : Tokens.curveExpressiveFastSpatial)
            : Tokens.curveStandard
        fadeMotion.to = open ? 1 : 0
        fadeMotion.duration = Theme.motion(open
            ? Tokens.durationEffects : Tokens.durationSurfaceExit)
        motion.start()
    }

    onOpenChanged: animate()
    Component.onCompleted: if (open) animate()

    ParallelAnimation {
        id: motion
        NumberAnimation {
            id: revealMotion
            target: root
            property: "reveal"
            easing.type: Easing.BezierSpline
        }
        NumberAnimation {
            id: fadeMotion
            target: root
            property: "fade"
        }
    }
}
