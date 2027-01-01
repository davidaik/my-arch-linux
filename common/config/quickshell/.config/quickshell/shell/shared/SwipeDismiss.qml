import QtQuick
import "Tokens.js" as Tokens

// Swipe-to-dismiss for a card in a StyledListView (dots-hyprland notification
// cards, D-313). The card binds its left margin to `offset`: it follows the
// pointer, its neighbours lean along, and past 70 px it slides out before
// `dismissed` is emitted.
DragManager {
    id: root

    property var view: null
    property int listIndex: -1
    property real cardWidth: width
    property real threshold: 70
    property real overshoot: 20

    property bool leaving: false
    property real slideOut: 0
    readonly property real offset: {
        if (leaving)
            return slideOut
        if (!view || view.dragIndex < 0)
            return 0
        var steps = Math.abs(view.dragIndex - listIndex)
        if (steps === 0)
            return view.dragDistance
        if (Math.abs(view.dragDistance) > threshold)
            return 0
        return steps === 1 ? view.dragDistance * 0.3
            : steps === 2 ? view.dragDistance * 0.1 : 0
    }

    signal dismissed()

    function dismiss(left) {
        if (leaving)
            return
        slideOut = offset
        leaving = true
        if (view)
            view.resetDrag()
        slideAnimation.to = (cardWidth + overshoot) * (left ? -1 : 1)
        slideAnimation.start()
    }

    automaticallyReset: false
    onDraggingChanged: {
        if (dragging && view)
            view.dragIndex = listIndex
    }
    onDragPressed: (diffX, diffY) => {
        if (view && !leaving)
            view.dragDistance = diffX
    }
    onDragReleased: (diffX, diffY) => {
        if (moved && Math.abs(diffX) > threshold)
            dismiss(diffX < 0)
        else if (view && view.dragIndex === listIndex)
            view.resetDrag()
        resetDrag()
    }

    NumberAnimation {
        id: slideAnimation
        target: root
        property: "slideOut"
        duration: Theme.motion(Tokens.durationDefaultSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        onFinished: root.dismissed()
    }
}
