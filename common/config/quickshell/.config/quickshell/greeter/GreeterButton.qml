import QtQuick
import QtQuick.Layouts
import "shared/Tokens.js" as Tokens

// Focusable, touch-sized (44 px, DESIGN-15) greeter button. Keyboard: Tab to
// focus, Enter/Space to activate; pointer/touch: click or tap.
Rectangle {
    id: button

    property string icon: ""
    property string text: ""
    property bool primary: false
    // Secondary button of a dialog (D-335).
    property bool tonal: false
    property bool selected: false

    signal activated()

    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    implicitHeight: Tokens.touchTarget
    implicitWidth: Math.max(Tokens.touchTarget, buttonRow.implicitWidth + Tokens.gapLarge * 2)
    radius: primary || tonal ? height / 2 : Tokens.radiusSmall

    color: {
        if (primary)
            return buttonMouse.containsMouse || activeFocus ? Tokens.colPrimaryHover : Tokens.colPrimary
        if (tonal)
            return buttonMouse.containsMouse || activeFocus ? Tokens.colSecondaryContainerHover : Tokens.colSecondaryContainer
        if (selected)
            return activeFocus || buttonMouse.containsMouse ? Tokens.colLayer1Active : Tokens.colPrimaryContainer
        if (buttonMouse.containsMouse)
            return Tokens.colLayer1Hover
        if (activeFocus)
            return Tokens.colLayer1Active
        return Tokens.colLayer1
    }
    border.width: primary || tonal ? 0 : activeFocus ? 2 : 1
    border.color: activeFocus ? Tokens.colPrimary : (selected ? Tokens.colPrimary : Tokens.colLayer1Border)

    Behavior on color {
        ColorAnimation { duration: Tokens.durationEffects }
    }

    // The border is not visible on the filled buttons.
    Rectangle {
        visible: button.activeFocus && (button.primary || button.tonal)
        anchors.fill: parent
        anchors.margins: -(Tokens.dialogFocusGap + Tokens.dialogFocusRing)
        radius: height / 2
        color: "transparent"
        border.width: Tokens.dialogFocusRing
        border.color: Tokens.colOnSurface
    }

    RowLayout {
        id: buttonRow
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        Icon {
            visible: button.icon !== ""
            name: button.icon
            size: Tokens.iconSize
            color: button.primary ? Tokens.colOnPrimary
                : button.tonal ? Tokens.colOnSecondaryContainer
                : button.selected ? Tokens.colOnPrimaryContainer : Tokens.colOnLayer1
        }

        Text {
            visible: button.text !== ""
            text: button.text
            color: button.primary ? Tokens.colOnPrimary
                : button.tonal ? Tokens.colOnSecondaryContainer
                : button.selected ? Tokens.colOnPrimaryContainer : Tokens.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Tokens.fontSizeSmall
            font.weight: Tokens.weightBody
        }
    }

    MouseArea {
        id: buttonMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            button.forceActiveFocus()
            button.activated()
        }
    }

    Keys.onReturnPressed: button.activated()
    Keys.onEnterPressed: button.activated()
    Keys.onSpacePressed: button.activated()
}
