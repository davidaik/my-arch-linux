import QtQuick
import "Tokens.js" as Tokens

// Drag gesture helper — dots-hyprland DragManager (D-219). A MouseArea that
// tracks left-button drag deltas, exposes the dragged region and resets on
// release when `automaticallyReset` is set (notification swipe-dismiss).
MouseArea {
    id: root

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton

    property bool interactive: true
    property bool automaticallyReset: true
    readonly property real dragDiffX: _dragDiffX
    readonly property real dragDiffY: _dragDiffY
    property real startX: 0
    property real startY: 0
    property real regionTopLeftX: Math.min(startX, startX + _dragDiffX)
    property real regionTopLeftY: Math.min(startY, startY + _dragDiffY)
    property real regionWidth: Math.abs(_dragDiffX)
    property real regionHeight: Math.abs(_dragDiffY)

    signal dragPressed(real diffX, real diffY)
    signal dragReleased(real diffX, real diffY)

    property bool dragging: false
    // The pointer left the press point, so the release is not a click; once
    // that is sideways, a surrounding list may no longer take the gesture.
    property bool moved: false
    preventStealing: moved && Math.abs(_dragDiffX) > Math.abs(_dragDiffY)
    property real _dragDiffX: 0
    property real _dragDiffY: 0

    function resetDrag() {
        _dragDiffX = 0
        _dragDiffY = 0
    }

    onPressed: (mouse) => {
        moved = false
        if (!root.interactive) {
            if (mouse.button === Qt.LeftButton)
                mouse.accepted = false
            return
        }
        if (mouse.button === Qt.LeftButton) {
            startX = mouse.x
            startY = mouse.y
        }
    }
    onReleased: (mouse) => {
        if (!root.interactive)
            return
        dragging = false
        root.dragReleased(_dragDiffX, _dragDiffY)
        if (root.automaticallyReset)
            root.resetDrag()
    }
    onPositionChanged: (mouse) => {
        if (!root.interactive)
            return
        if (mouse.buttons & Qt.LeftButton) {
            root._dragDiffX = mouse.x - startX
            root._dragDiffY = mouse.y - startY
            if (!root.moved && Math.max(Math.abs(root._dragDiffX),
                    Math.abs(root._dragDiffY)) < 8)
                return
            root.moved = true
            root.dragging = true
            root.dragPressed(_dragDiffX, _dragDiffY)
        }
    }
    // Taken over by the list: end the drag where it started.
    onCanceled: {
        if (!root.interactive)
            return
        dragging = false
        root.dragReleased(0, 0)
        root.resetDrag()
    }
}
