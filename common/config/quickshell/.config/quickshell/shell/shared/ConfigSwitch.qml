import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSwitch (D-189, D-193): a full-width clickable row — 19 px
// symbol, 15 px label in colOnSecondaryContainer, trailing Material 3 switch
// (our Switch matches dots StyledSwitch, D-175). Hover uses the layer-1 state
// colour on a 12 px radius, press the layer-1 active colour, with a clipped
// ripple click effect and an optional tooltip; clicking anywhere on the row
// toggles.
Item {
    id: root

    property string icon: ""
    property string text: ""
    property bool checked: false
    property string tooltip: ""
    property string tooltipPlacement: "top"
    // `enabled` is Item.enabled (not redeclared) — D-144.

    readonly property bool hovered: rowMouse.containsMouse || switchWidget.hovered

    signal toggled(bool value)

    Layout.fillWidth: true
    // dots ConfigSwitch is a Basic-style Button: padding 6 + horizontal 2 =
    // 8 px left/right content inset (matches ConfigSpinBox/ConfigSlider's
    // 8 px Layout margins) around a full-width hover background (D-198).
    implicitWidth: row.implicitWidth + Tokens.settingsRowPadding * 2
    implicitHeight: row.implicitHeight + Tokens.settingsRowPadding * 2
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusSmall
        color: root.enabled && root.hovered
            ? (rowMouse.pressed ? Theme.c.colLayer1Active : Theme.c.colLayer1Hover)
            : "transparent"
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: Tokens.radiusSmall
        color: Theme.c.colLayer1Active
        rippleEnabled: root.enabled
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => ripple.fire(mouse.x, mouse.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: root.toggled(!root.checked)
    }

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.settingsRowPadding
        anchors.rightMargin: Tokens.settingsRowPadding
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
            id: switchWidget
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Tokens.switchWidth
            implicitHeight: Tokens.switchHeight
            checked: root.checked
            onToggled: (value) => root.toggled(value)
        }
    }

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled
        placement: root.tooltipPlacement
    }
}
