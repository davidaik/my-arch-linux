import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Notification group expand chevron — dots-hyprland
// NotificationGroupExpandButton (D-219). Shows the notification count (when
// more than one) and a rotating down chevron.
RippleButton {
    id: root

    required property int count
    required property bool expanded
    property real fontSize: Tokens.fontSizeSmaller
    property real iconSize: Tokens.fontSizeNormal

    implicitHeight: fontSize + 4 * 2
    implicitWidth: Math.max(contentItem.implicitWidth + 5 * 2, 30)
    Layout.alignment: Qt.AlignVCenter
    Layout.fillHeight: false

    buttonRadius: Tokens.radiusFull
    colBackground: Tokens.mix(Theme.c.colLayer2,
        Theme.c.colLayer2Hover, 0.5)
    colBackgroundHover: Theme.c.colLayer2Hover
    colRipple: Theme.c.colLayer2Active

    contentItem: Item {
        anchors.centerIn: parent
        implicitWidth: contentRow.implicitWidth

        RowLayout {
            id: contentRow
            anchors.centerIn: parent
            spacing: 3

            StyledText {
                Layout.leftMargin: 4
                visible: root.count > 1
                text: root.count
                font.pixelSize: Theme.fs(root.fontSize)
            }
            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: root.iconSize
                color: Theme.c.colOnLayer2
                rotation: root.expanded ? 180 : 0

                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveEffects
                    }
                }
            }
        }
    }
}
