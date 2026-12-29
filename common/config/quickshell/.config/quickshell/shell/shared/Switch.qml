import QtQuick
import "Tokens.js" as Tokens

// Shared toggle switch (DESIGN-12, control center / settings / DND). Touch
// target height 44 px; the track itself is 44 × 24 px with a pill radius.
Item {
    id: root

    property bool checked: false
    property string text: ""
    // `enabled` is Item.enabled (default true) — not redeclared (D-144).

    signal toggled(bool checked)

    implicitWidth: Math.max(Tokens.touchTarget, row.implicitWidth)
    implicitHeight: Tokens.touchTarget
    opacity: enabled ? 1 : 0.45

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
            width: Tokens.touchTarget
            height: 24
            radius: Tokens.radiusFull
            color: root.checked ? Theme.c.colPrimary : Theme.c.colSurfaceVariant
            border.width: 1
            border.color: root.checked ? Theme.c.colPrimary : Theme.c.colOutline

            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Rectangle {
                id: knob
                width: 18
                height: 18
                radius: Tokens.radiusFull
                y: 3
                x: root.checked ? track.width - width - 3 : 3
                color: root.checked ? Theme.c.colOnPrimary : Theme.c.colOutline
                Behavior on x {
                    NumberAnimation { duration: Theme.motion(Tokens.durationFastSpatial); easing.type: Easing.OutCubic }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        // Controlled component: the caller binds `checked` to its model and
        // updates the model in onToggled; the binding stays alive so live
        // changes from the service update the switch (SHELL-4, Phase 7).
        onClicked: root.toggled(!root.checked)
    }
}
