import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Smooth-scrolling flickable — dots-hyprland StyledFlickable (D-219).
// Stacks wheel deltas while the content-position animation runs and uses the
// shared slim scrollbar.
Flickable {
    id: root

    maximumFlickVelocity: 3500
    boundsBehavior: Flickable.DragOverBounds

    property real touchpadScrollFactor: 100
    property real mouseScrollFactor: 50
    property real mouseScrollDeltaThreshold: 120
    property bool fasterTouchpadScroll: true
    // Accumulated scroll destination so wheel deltas stack while animating.
    property real scrollTargetY: 0

    // Moves without the scroll animation, for example to a new page's top.
    function jumpTo(y) {
        scrollBehavior.enabled = false
        contentY = Math.max(0, Math.min(y, contentHeight - height))
        scrollTargetY = contentY
        scrollBehavior.enabled = true
    }

    ScrollBar.vertical: StyledScrollBar {}

    MouseArea {
        visible: root.fasterTouchpadScroll
        anchors.fill: parent
        acceptedButtons: Qt.NoButton

        onWheel: (wheelEvent) => {
            var delta = wheelEvent.angleDelta.y / root.mouseScrollDeltaThreshold
            // A touchpad reports continuous small deltas; a mouse wheel ±120.
            var scrollFactor = Math.abs(wheelEvent.angleDelta.y)
                >= root.mouseScrollDeltaThreshold
                ? root.mouseScrollFactor : root.touchpadScrollFactor
            var maxY = Math.max(0, root.contentHeight - root.height)
            var base = scrollAnim.running ? root.scrollTargetY : root.contentY
            var targetY = Math.max(0, Math.min(base - delta * scrollFactor, maxY))
            root.scrollTargetY = targetY
            root.contentY = targetY
            wheelEvent.accepted = true
        }
    }

    Behavior on contentY {
        id: scrollBehavior
        NumberAnimation {
            id: scrollAnim
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveStandardDecel
        }
    }

    onContentYChanged: {
        if (!scrollAnim.running)
            root.scrollTargetY = root.contentY
    }
}
