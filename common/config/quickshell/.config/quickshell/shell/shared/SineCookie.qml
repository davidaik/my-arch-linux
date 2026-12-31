import QtQuick
import QtQuick.Shapes
import "Tokens.js" as Tokens

// Old sine-wave cookie clock background — dots-hyprland SineCookie (D-201,
// D-219). A sine-modulated circle that optionally rotates constantly.
Item {
    id: root

    property real sides: 12
    property int implicitSize: 100
    property real amplitude: implicitSize / 50
    property int renderPoints: 360
    property color color: Theme.c.colPrimaryContainer
    property alias strokeWidth: shapePath.strokeWidth
    property bool constantlyRotate: false
    property real shapeRotation: 0

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Timer {
        interval: 16
        repeat: true
        running: root.constantlyRotate
        onTriggered: root.shapeRotation += 0.05
    }

    Behavior on sides {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    Shape {
        id: shape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: shapePath
            strokeWidth: 0
            fillColor: root.color
            pathHints: ShapePath.PathSolid & ShapePath.PathNonIntersecting

            PathPolyline {
                property var pointsList: {
                    var points = []
                    var cx = shape.width / 2
                    var cy = shape.height / 2
                    var steps = root.renderPoints
                    var radius = root.implicitSize / 2 - root.amplitude
                    for (var i = 0; i <= steps; i++) {
                        var angle = (i / steps) * 2 * Math.PI
                        var rotatedAngle = angle * root.sides + Math.PI / 2
                            + (root.shapeRotation
                                * (root.constantlyRotate ? 1 : 0))
                        var wave = Math.sin(rotatedAngle) * root.amplitude
                        points.push(Qt.point(
                            Math.cos(angle) * (radius + wave) + cx,
                            Math.sin(angle) * (radius + wave) + cy))
                    }
                    return points
                }
                path: pointsList
            }
        }
    }
}
