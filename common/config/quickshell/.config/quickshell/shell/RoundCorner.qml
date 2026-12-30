import QtQuick
import QtQuick.Shapes
import "shared"

// Rounded screen-corner decorator (dots-hyprland RoundCorner, D-170). Draws the
// surface-coloured area *outside* a quarter circle so the square corner of the
// bar becomes a rounded corner of radius `implicitSize`.
Item {
    id: root

    enum Corner { TopLeft, TopRight, BottomLeft, BottomRight }
    property var corner: RoundCorner.Corner.BottomLeft
    property int implicitSize: 25
    property color color: Theme.c.colLayer0

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    readonly property bool isTopLeft: corner === RoundCorner.Corner.TopLeft
    readonly property bool isBottomLeft: corner === RoundCorner.Corner.BottomLeft
    readonly property bool isTopRight: corner === RoundCorner.Corner.TopRight
    readonly property bool isBottomRight: corner === RoundCorner.Corner.BottomRight
    readonly property bool isTop: isTopLeft || isTopRight
    readonly property bool isBottom: isBottomLeft || isBottomRight
    readonly property bool isLeft: isTopLeft || isBottomLeft
    readonly property bool isRight: isTopRight || isBottomRight

    Shape {
        id: shape
        anchors {
            top: root.isTop ? parent.top : undefined
            bottom: root.isBottom ? parent.bottom : undefined
            left: root.isLeft ? parent.left : undefined
            right: root.isRight ? parent.right : undefined
        }
        layer.enabled: true
        layer.smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: shapePath
            strokeWidth: 0
            fillColor: root.color
            pathHints: ShapePath.PathSolid & ShapePath.PathNonIntersecting

            startX: switch (root.corner) {
            case RoundCorner.Corner.TopLeft:
            case RoundCorner.Corner.BottomLeft: return 0
            case RoundCorner.Corner.TopRight:
            case RoundCorner.Corner.BottomRight: return root.implicitSize
            }
            startY: switch (root.corner) {
            case RoundCorner.Corner.TopLeft:
            case RoundCorner.Corner.TopRight: return 0
            case RoundCorner.Corner.BottomLeft:
            case RoundCorner.Corner.BottomRight: return root.implicitSize
            }
            PathAngleArc {
                moveToStart: false
                centerX: root.implicitSize - shapePath.startX
                centerY: root.implicitSize - shapePath.startY
                radiusX: root.implicitSize
                radiusY: root.implicitSize
                startAngle: switch (root.corner) {
                case RoundCorner.Corner.TopLeft: return 180
                case RoundCorner.Corner.TopRight: return -90
                case RoundCorner.Corner.BottomLeft: return 90
                case RoundCorner.Corner.BottomRight: return 0
                }
                sweepAngle: 90
            }
            PathLine {
                x: shapePath.startX
                y: shapePath.startY
            }
        }
    }
}
