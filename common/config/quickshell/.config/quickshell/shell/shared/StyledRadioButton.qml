import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 radio row — dots-hyprland StyledRadioButton (D-219).
// 20 px ring with a primary inner dot and a soft hover halo; `description`
// replaces the button label and wraps.
RadioButton {
    id: root

    property string description: ""
    property color activeColor: Theme.c.colPrimary
    property color inactiveColor: Theme.c.m3onSurfaceVariant

    padding: 4
    hoverEnabled: true
    implicitHeight: contentItem.implicitHeight + padding * 2

    PointingHandInteraction {}

    indicator: Item {}

    contentItem: RowLayout {
        spacing: 12

        Rectangle {
            id: radio
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            radius: Tokens.radiusFull
            border.color: root.checked ? root.activeColor : root.inactiveColor
            border.width: 2
            color: "transparent"

            Rectangle {
                anchors.centerIn: parent
                width: root.checked ? 10 : 4
                height: width
                radius: Tokens.radiusFull
                color: root.activeColor
                opacity: root.checked ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationDefaultSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: root.hovered ? 40 : 20
                height: width
                radius: Tokens.radiusFull
                color: Theme.c.m3onSurface
                opacity: root.hovered ? 0.1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationDefaultSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                    }
                }
            }
        }

        StyledText {
            text: root.description
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.c.m3onSurface
        }
    }
}
