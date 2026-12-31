import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Slim overlay scrollbar — dots-hyprland StyledScrollBar (D-219).
// 4 px wide rounded thumb in colOnSurfaceVariant at 50 % opacity, shown only
// while hovered/pressed (or always when policy is AlwaysOn).
ScrollBar {
    id: root

    policy: ScrollBar.AsNeeded
    topPadding: Tokens.radiusNormal
    bottomPadding: Tokens.radiusNormal
    active: hovered || pressed

    contentItem: Rectangle {
        implicitWidth: 4
        implicitHeight: root.visualSize
        radius: width / 2
        color: Theme.c.colOnSurfaceVariant
        opacity: root.policy === ScrollBar.AlwaysOn
            || (root.active && root.size < 1.0) ? 0.5 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
    }
}
