import QtQuick
import "Tokens.js" as Tokens

// Rotating Material-shape loading indicator — dots-hyprland
// MaterialLoadingIndicator (D-219). Primary-container circle with a 70 %
// shape that leaps through the reference shape list every 800 ms while
// loading.
Rectangle {
    id: root

    property bool loading: true
    property color shapeColor: Theme.c.colOnPrimaryContainer
    property double pullProgress: 0
    property double implicitSize: 48
    property double baseShapeSize: root.implicitSize * 0.7
    property double leapZoomSize: root.baseShapeSize * 1.2
    property double leapZoomProgress: 0

    property list<var> shapes: [
        MaterialShape.Shape.SoftBurst,
        MaterialShape.Shape.Cookie9Sided,
        MaterialShape.Shape.Pentagon,
        MaterialShape.Shape.Pill,
        MaterialShape.Shape.Sunny,
        MaterialShape.Shape.Cookie4Sided,
        MaterialShape.Shape.Oval
    ]
    property int shapeIndex: 0
    property double pullRotation: root.loading
        ? 0 : -(root.pullProgress * 360)
    property double continuousRotation: 0
    property double leapRotation: 0

    implicitWidth: implicitSize
    implicitHeight: implicitSize
    radius: Math.min(width, height) / 2
    color: Theme.c.colPrimaryContainer
    rotation: pullRotation + continuousRotation + leapRotation

    RotationAnimation on continuousRotation {
        running: root.loading
        duration: 12000
        easing.type: Easing.Linear
        loops: Animation.Infinite
        from: 0
        to: 360
    }
    Timer {
        interval: 800
        running: root.loading
        repeat: true
        onTriggered: leapAnimation.start()
    }
    ParallelAnimation {
        id: leapAnimation
        PropertyAction {
            target: root
            property: "shapeIndex"
            value: (root.shapeIndex + 1) % root.shapes.length
        }
        RotationAnimation {
            target: root
            direction: RotationAnimation.Shortest
            property: "leapRotation"
            to: (root.leapRotation + 90) % 360
            duration: 350
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            property: "leapZoomProgress"
            from: 0
            to: 1
            duration: 750
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveStandard
        }
    }

    MaterialShape {
        id: shape
        anchors.centerIn: parent
        shape: root.shapes[root.shapeIndex]
        implicitSize: {
            var leapZoomDiff = root.leapZoomSize - root.baseShapeSize
            var firstHalf = Math.min(root.leapZoomProgress, 0.5) * 2
            var secondHalf = Math.max(root.leapZoomProgress - 0.5, 0) * 2
            return root.baseShapeSize + leapZoomDiff * firstHalf
                - leapZoomDiff * secondHalf
        }
        color: root.shapeColor
    }
}
