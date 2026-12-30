import QtQuick
import QtQuick.Shapes
import "shared"
import "shared/Tokens.js" as Tokens

// Filled circular progress ring used by the bar resources and media modules
// (dots ClippedFilledCircularProgress, D-170): a translucent circle in the
// progress colour with a 2 px round-capped arc for the value.
Item {
    id: root

    property real value: 0
    property real ringSize: Tokens.barResourceSize
    property real lineWidth: Tokens.barResourceLineWidth
    property color fillColor: Theme.c.colOnSecondaryContainer
    property color trackColor: Tokens.withAlpha(fillColor, 0.5)

    readonly property real arcRadius: ringSize / 2 - lineWidth / 2 - 0.5

    implicitWidth: ringSize
    implicitHeight: ringSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.trackColor
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.fillColor
            strokeWidth: root.lineWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: -90
                sweepAngle: Math.max(0, Math.min(360, root.value * 360))
            }
        }
    }

}
