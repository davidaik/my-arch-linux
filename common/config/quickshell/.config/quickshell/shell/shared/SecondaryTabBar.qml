import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 secondary tab bar — dots-hyprland SecondaryTabBar (D-219).
// 3 px primary indicator pill under the active tab, 1 px outline-variant
// bottom border and wheel tab cycling.
TabBar {
    id: root

    property real indicatorPadding: 8

    Layout.fillWidth: true

    background: Item {
        WheelHandler {
            onWheel: (event) => {
                if (event.angleDelta.y < 0)
                    root.incrementCurrentIndex()
                else if (event.angleDelta.y > 0)
                    root.decrementCurrentIndex()
            }
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }

        Rectangle {
            id: activeIndicator
            z: 9999
            anchors.bottom: parent.bottom
            topLeftRadius: height
            topRightRadius: height
            bottomLeftRadius: 0
            bottomRightRadius: 0
            color: Theme.c.colPrimary
            readonly property real baseWidth: root.count > 0
                ? root.width / root.count : 0
            height: 3
            x: Math.min(root.currentIndex, root.currentIndex) * baseWidth
                + root.indicatorPadding
            width: baseWidth - root.indicatorPadding * 2

            Behavior on x {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                }
            }
        }

        Rectangle {
            z: 9998
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.c.colOutlineVariant
        }
    }
}
