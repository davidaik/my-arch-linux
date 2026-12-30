import QtQuick
import "Tokens.js" as Tokens

// Shared Material 3 toggle switch — dots StyledSwitch (D-175; DESIGN-12,
// control center / settings / DND). 39 × 24 px track, 1.5 px border,
// 18 px checked / 12 px unchecked / 21 px pressed thumb, layer-2 text.
Item {
    id: root

    property bool checked: false
    property string text: ""
    // `enabled` is Item.enabled (default true) — not redeclared (D-144).

    signal toggled(bool checked)

    implicitWidth: Math.max(Tokens.touchTarget, row.implicitWidth)
    implicitHeight: Tokens.touchTarget
    opacity: enabled ? 1 : 0.45

    readonly property bool pressed: switchMouse.pressed
    readonly property bool hovered: switchMouse.containsMouse

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapMedium

        Text {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Rectangle {
            id: track
            width: Tokens.switchWidth
            height: Tokens.switchHeight
            radius: Tokens.radiusFull
            color: root.checked ? Theme.c.colPrimary
                : Theme.c.m3surfaceContainerHighest
            border.width: Tokens.switchBorderWidth
            border.color: root.checked ? Theme.c.colPrimary : Theme.c.colOutline

            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
            Behavior on border.color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Rectangle {
                id: knob
                readonly property real targetSize: root.pressed
                    ? Tokens.switchThumbPressed
                    : (root.checked ? Tokens.switchThumbChecked
                        : Tokens.switchThumbUnchecked)
                readonly property real targetX: root.checked
                    ? (root.pressed ? Tokens.switchThumbPressedCheckedMargin
                        : Tokens.switchThumbCheckedMargin)
                    : (root.pressed ? Tokens.switchThumbPressedUncheckedMargin
                        : Tokens.switchThumbUncheckedMargin)
                width: targetSize
                height: targetSize
                radius: Tokens.radiusFull
                x: targetX
                anchors.verticalCenter: parent.verticalCenter
                color: root.checked ? Theme.c.colOnPrimary : Theme.c.colOutline

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on x {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }
            }
        }
    }

    MouseArea {
        id: switchMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Controlled component: the caller binds `checked` to its model and
        // updates the model in onToggled; the binding stays alive so live
        // changes from the service update the switch (SHELL-4, Phase 7).
        onClicked: root.toggled(!root.checked)
    }
}
