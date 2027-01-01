import QtQuick
import "Tokens.js" as Tokens

// Notification group expand button (D-219, D-314): a pill with the notification
// count (when more than one) and a chevron. Expanded, it is squarer and tonal.
MorphButton {
    id: root

    required property int count
    required property bool expanded
    property bool critical: false

    implicitHeight: Tokens.notificationExpandHeight
    implicitWidth: Math.max(Tokens.notificationExpandWidth,
        contentRow.implicitWidth + Tokens.notificationExpandPadX * 2)
    leftRadius: expanded ? Tokens.controlRadiusPressed : height / 2
    pressedRadius: Tokens.controlNotificationButtonRadiusPressed
    color: critical ? Theme.c.colErrorContainerActive
        : (expanded ? Theme.c.colSecondaryContainer : Theme.c.colLayer4Base)
    contentColor: critical ? Theme.c.colOnErrorContainer
        : (expanded ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer4)

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: Tokens.controlConnectedGap

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.count > 1
            text: root.count
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            color: root.contentColor
        }
        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "keyboard_arrow_down"
            iconSize: Tokens.controlNotificationIconSize
            color: root.contentColor
            rotation: root.expanded ? 180 : 0

            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                }
            }
        }
    }
}
