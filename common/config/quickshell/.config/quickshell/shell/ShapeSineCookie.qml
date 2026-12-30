import QtQuick
import QtQuick.Shapes
import "shared"

// Old sine-wave cookie implementation (dots SineCookie, D-201): the clock
// background as a rotating sine-modulated circle.
Item {
    id: root

    property real sides: 12
    property real implicitSize: 100
    property real amplitude: implicitSize / 50
    property int renderPoints: 360
    property color color: Theme.c.colPrimaryContainer
    property real shapeRotation: 0

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Timer {
        interval: 16
        repeat: true
        running: ShellSettings.bgCookieConstantlyRotate
        onTriggered: root.shapeRotation += 0.05
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            fillColor: root.color
            pathHints: ShapePath.PathSolid & ShapePath.PathNonIntersecting

            PathPolyline {
                path: {
                    var points = []
                    var cx = root.width / 2
                    var cy = root.height / 2
                    var steps = root.renderPoints
                    var radius = root.implicitSize / 2 - root.amplitude
                    for (var i = 0; i <= steps; i++) {
                        var angle = (i / steps) * 2 * Math.PI
                        var rotatedAngle = angle * root.sides + Math.PI / 2
                            + (root.shapeRotation * (ShellSettings.bgCookieConstantlyRotate ? 1 : 0))
                        var wave = Math.sin(rotatedAngle) * root.amplitude
                        var x = Math.cos(angle) * (radius + wave) + cx
                        var y = Math.sin(angle) * (radius + wave) + cy
                        points.push(Qt.point(x, y))
                    }
                    return points
                }
            }
        }
    }
}
