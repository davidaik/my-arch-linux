import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSwitch (D-189): a full-width clickable row — 19 px
// symbol, 15 px label in colOnSecondaryContainer, trailing Material 3 switch
// (our Switch matches dots StyledSwitch, D-175). Hover uses the layer-1 state
// colour on a 12 px radius; clicking anywhere on the row toggles.
Item {
    id: root

    property string icon: ""
    property string text: ""
    property bool checked: false
    // `enabled` is Item.enabled (not redeclared) — D-144.

    signal toggled(bool value)

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight + Tokens.settingsRowPadding * 2
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusSmall
        color: rowMouse.containsMouse && root.enabled ? Theme.c.colLayer1Hover : "transparent"
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapMedium

        Icon {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignVCenter
            name: root.icon
            size: Tokens.settingsChoiceIconSize
            color: Theme.c.colOnSecondaryContainer
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            color: Theme.c.colOnSecondaryContainer
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
        // dots ConfigSwitch puts the 39 × 24 px StyledSwitch in a 24 px
        // content row (the switch is not a 44 px touch target there — the
        // whole row is clickable), so the row is 24 + 8 × 2 = 40 px tall.
        Switch {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Tokens.switchWidth
            implicitHeight: Tokens.switchHeight
            checked: root.checked
            onToggled: (value) => root.toggled(value)
        }
    }
}
