import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland RippleButtonWithIcon (D-189, D-193): 35 px layer-2 button
// with a 19 px symbol and 15 px label in colOnSecondaryContainer, 12 px
// radius, layer-2 hover / active states, a clipped ripple click effect and an
// optional tooltip. `flat` renders transparent on a PrimaryContainer surface
// (NoticeBox actions) with primary-container state colours and
// onPrimaryContainer text.
Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property bool flat: false
    property string tooltip: ""
    property string tooltipPlacement: "top"
    // Keycap hints shown after the label (dots KeyboardKey row, D-195).
    property var shortcutKeys: []

    readonly property bool hovered: buttonMouse.containsMouse

    signal clicked()

    implicitWidth: contentRow.implicitWidth + Tokens.settingsButtonPadH * 2
    implicitHeight: Tokens.settingsButtonHeight
    radius: Tokens.radiusSmall
    color: buttonMouse.pressed
        ? (root.flat ? Theme.c.colPrimaryContainerActive : Theme.c.colLayer2Active)
        : root.hovered
            ? (root.flat ? Theme.c.colPrimaryContainerHover : Theme.c.colLayer2Hover)
            : (root.flat ? "transparent" : Theme.c.colLayer2)
    opacity: enabled ? 1 : 0.4
    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: root.radius
        color: root.flat ? Theme.c.colPrimaryContainerActive : Theme.c.colLayer1Active
        rippleEnabled: root.enabled
    }

    RowLayout {
        id: contentRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.settingsButtonPadH
        anchors.rightMargin: Tokens.settingsButtonPadH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall

        Icon {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignVCenter
            name: root.icon
            size: Tokens.settingsChoiceIconSize
            color: root.flat ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSecondaryContainer
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            color: root.flat ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSecondaryContainer
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Row {
            visible: (root.shortcutKeys || []).length > 0
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.gapTiny

            Repeater {
                model: root.shortcutKeys || []

                delegate: KeyCap {
                    key: String(modelData)
                }
            }
        }
    }

    MouseArea {
        id: buttonMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => ripple.fire(mouse.x, mouse.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: root.clicked()
    }

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled
        placement: root.tooltipPlacement
    }
}
