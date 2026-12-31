import QtQuick
import QtQuick.Shapes
import "Tokens.js" as Tokens

// Rounded screen-corner decorator — dots-hyprland RoundCorner (D-219, moved
// from the shell root in D-219). Draws the surface-coloured area outside a
// quarter circle so a square corner becomes a rounded corner.
Item {
    id: root

    // Keep both dots (`CornerEnum`) and our earlier `Corner` name available.
    enum Corner { TopLeft, TopRight, BottomLeft, BottomRight }
    enum CornerEnum { TopLeft, TopRight, BottomLeft, BottomRight }

    property var corner: RoundCorner.Corner.TopLeft
    property alias leftVisualMargin: shape.anchors.leftMargin
    property alias topVisualMargin: shape.anchors.topMargin
    property alias rightVisualMargin: shape.anchors.rightMargin
    property alias bottomVisualMargin: shape.anchors.bottomMargin

    property int implicitSize: Tokens.barScreenRounding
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

            startX: (root.corner === RoundCorner.Corner.TopLeft
                || root.corner === RoundCorner.Corner.BottomLeft)
                ? 0 : root.implicitSize
            startY: (root.corner === RoundCorner.Corner.TopLeft
                || root.corner === RoundCorner.Corner.TopRight)
                ? 0 : root.implicitSize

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
                default: return 0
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
