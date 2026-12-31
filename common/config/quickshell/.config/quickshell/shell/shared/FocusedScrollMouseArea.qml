import QtQuick

// Hover/scroll gesture area — dots-hyprland FocusedScrollMouseArea (D-219).
// Emits scrollUp/Down while the pointer is inside and movedAway() once the
// pointer moves past `moveThreshold` or leaves.
MouseArea {
    id: root

    signal scrollUp(int delta)
    signal scrollDown(int delta)
    signal movedAway()

    property bool hovered: false
    property real lastScrollX: 0
    property real lastScrollY: 0
    property bool trackingScroll: false
    property real moveThreshold: 20

    acceptedButtons: Qt.LeftButton
    hoverEnabled: true

    onEntered: hovered = true
    onExited: {
        hovered = false
        trackingScroll = false
    }
    onWheel: (event) => {
        if (event.angleDelta.y < 0)
            root.scrollDown(event.angleDelta.y)
        else if (event.angleDelta.y > 0)
            root.scrollUp(event.angleDelta.y)
        root.lastScrollX = event.x
        root.lastScrollY = event.y
        root.trackingScroll = true
    }
    onPositionChanged: (mouse) => {
        if (!root.trackingScroll)
            return
        var dx = mouse.x - root.lastScrollX
        var dy = mouse.y - root.lastScrollY
        if (Math.sqrt(dx * dx + dy * dy) > root.moveThreshold) {
            root.movedAway()
            root.trackingScroll = false
        }
    }
    onContainsMouseChanged: {
        if (!root.containsMouse && root.trackingScroll) {
            root.movedAway()
            root.trackingScroll = false
        }
    }
}
