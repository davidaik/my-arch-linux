import QtQuick
import QtQuick.Shapes
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Freehand circle selection visuals (dots-hyprland
// regionSelector/CircleSelectionDetails.qml): darken the whole screen and draw
// the pointer path as a stroked polyline. The parent computes the bounding box
// of the dragged points for the cropped region.
Item {
    id: root

    required property color color
    required property color overlayColor
    required property list<point> points

    property int strokeWidth: ShellSettings.regionCircleStrokeWidth

    Rectangle {
        id: darkenOverlay
        z: 1
        anchors.fill: parent
        color: root.overlayColor
    }

    Shape {
        id: shape
        z: 2
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: shapePath
            strokeWidth: root.strokeWidth
            pathHints: ShapePath.PathLinear
            fillColor: "transparent"
            strokeColor: root.color
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.points
            }
        }
    }
}
