import QtQuick
import QtQuick.Shapes
import "shared"
import "shared/Tokens.js" as Tokens

// Material shape behind an app icon in the launcher, which morphs into the
// nine-sided cookie while `active` (D-354). MaterialShape cannot morph: every
// outline here is a radius per angle, so two of them blend point by point.
Item {
    id: root

    property string shape: "circle"
    property bool active: false
    property color color: Theme.c.colPrimaryContainer
    property real size: 92
    property real blend: active ? 1 : 0

    readonly property var shapes: ["clover", "sunny", "square", "flower", "gem", "cookie7"]

    implicitWidth: size
    implicitHeight: size

    Behavior on blend {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationDefaultSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    // Distance from the centre, 1 at the furthest point.
    function radiusAt(name, angle) {
        switch (name) {
        case "cookie9": return 0.93 + 0.07 * Math.cos(9 * angle)
        case "cookie7": return 0.93 + 0.07 * Math.cos(7 * angle)
        case "sunny": return 0.93 + 0.07 * Math.cos(8 * angle)
        case "flower": return 0.90 + 0.10 * Math.cos(6 * angle)
        case "clover": return 0.84 + 0.16 * Math.cos(4 * angle)
        case "gem": return 0.95 + 0.05 * Math.cos(6 * angle + Math.PI)
        case "square": // superellipse
            return 0.86 / Math.pow(Math.pow(Math.abs(Math.cos(angle)), 5)
                + Math.pow(Math.abs(Math.sin(angle)), 5), 0.2)
        default: return 0.95
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: root.color

            PathPolyline {
                path: {
                    var points = []
                    var half = Math.min(root.width, root.height) / 2
                    for (var i = 0; i <= 180; i++) {
                        var angle = i / 180 * 2 * Math.PI
                        var from = root.radiusAt(root.shape, angle)
                        var to = root.radiusAt("cookie9", angle)
                        var r = half * (from + (to - from) * root.blend)
                        points.push(Qt.point(root.width / 2 + r * Math.sin(angle),
                            root.height / 2 - r * Math.cos(angle)))
                    }
                    return points
                }
            }
        }
    }
}
