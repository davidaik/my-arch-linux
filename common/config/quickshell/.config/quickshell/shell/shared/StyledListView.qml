import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Animated list view — dots-hyprland StyledListView (D-219). Same smooth
// wheel scrolling and slim scrollbar as StyledFlickable, plus add/remove/
// displaced transitions for notification lists and cards.
ListView {
    id: root

    spacing: Tokens.gapSmall
    property real removeOvershoot: 20
    property int dragIndex: -1
    property real dragDistance: 0
    property bool popin: true
    property bool animateAppearance: true
    property bool animateMovement: false
    property bool fasterTouchpadScroll: true
    property real touchpadScrollFactor: 100
    property real mouseScrollFactor: 50
    property real mouseScrollDeltaThreshold: 120
    property real scrollTargetY: 0

    maximumFlickVelocity: 3500
    boundsBehavior: Flickable.DragOverBounds
    ScrollBar.vertical: StyledScrollBar {}

    function resetDrag() {
        root.dragIndex = -1
        root.dragDistance = 0
    }

    MouseArea {
        visible: root.fasterTouchpadScroll
        anchors.fill: parent
        acceptedButtons: Qt.NoButton

        onWheel: (wheelEvent) => {
            var delta = wheelEvent.angleDelta.y / root.mouseScrollDeltaThreshold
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
        NumberAnimation {
            id: scrollAnim
            alwaysRunToEnd: true
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveStandardDecel
        }
    }
    onContentYChanged: {
        if (!scrollAnim.running)
            root.scrollTargetY = root.contentY
    }

    add: Transition {
        enabled: root.animateAppearance
        NumberAnimation {
            properties: root.popin ? "opacity,scale" : "opacity"
            from: 0
            to: 1
            duration: Theme.motion(Tokens.durationDefaultSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
    addDisplaced: Transition {
        enabled: root.animateAppearance
        ParallelAnimation {
            NumberAnimation {
                properties: "y"
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                properties: root.popin ? "opacity,scale" : "opacity"
                to: 1
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
    displaced: Transition {
        enabled: root.animateMovement
        ParallelAnimation {
            NumberAnimation {
                properties: "y"
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                properties: "opacity,scale"
                to: 1
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
    move: Transition {
        enabled: root.animateMovement
        ParallelAnimation {
            NumberAnimation {
                properties: "y"
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                properties: "opacity,scale"
                to: 1
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
    moveDisplaced: Transition {
        enabled: root.animateMovement
        ParallelAnimation {
            NumberAnimation {
                properties: "y"
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                properties: "opacity,scale"
                to: 1
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
    remove: Transition {
        enabled: root.animateAppearance
        ParallelAnimation {
            NumberAnimation {
                property: "x"
                to: root.width + root.removeOvershoot
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
    removeDisplaced: Transition {
        enabled: root.animateAppearance
        ParallelAnimation {
            NumberAnimation {
                properties: "y"
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
            NumberAnimation {
                properties: "opacity,scale"
                to: 1
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }
    }
}
