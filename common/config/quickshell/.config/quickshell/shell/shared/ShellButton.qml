import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Shared touch-sized (44 px where the surface allows, DESIGN-15) button with
// hover/active/focus states from the design tokens. Used for icon buttons in
// the bar and action buttons in panels/overlays.
Rectangle {
    id: button

    property string icon: ""
    property string text: ""
    property bool primary: false
    property bool selected: false
    property bool compact: false
    property int iconSize: Tokens.iconSize

    signal clicked()
    signal activated()

    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    implicitHeight: compact ? Tokens.barHeight - Tokens.gapSmall : Tokens.touchTarget
    implicitWidth: compact
        ? Math.max(icon !== "" && text === "" ? 32 : 36, buttonRow.implicitWidth + Tokens.gapMedium * 2)
        : Math.max(Tokens.touchTarget, buttonRow.implicitWidth + Tokens.gapLarge * 2)
    radius: primary ? Tokens.radiusFull : (compact ? Tokens.radiusSmall : Tokens.radiusSmall)

    color: {
        if (primary)
            return buttonMouse.containsMouse || activeFocus ? Theme.c.colPrimaryHover : Theme.c.colPrimary
        if (selected)
            return activeFocus || buttonMouse.containsMouse ? Theme.c.colLayer1Active : Theme.c.colPrimaryContainer
        if (buttonMouse.pressed)
            return Theme.c.colLayer1Active
        if (buttonMouse.containsMouse)
            return Theme.c.colLayer1Hover
        if (activeFocus)
            return Theme.c.colLayer1Active
        return compact ? "transparent" : Theme.c.colLayer1
    }
    border.width: activeFocus ? 2 : (compact && selected ? 1 : (compact ? 0 : 1))
    border.color: activeFocus
        ? Theme.c.colPrimary
        : (selected ? Theme.c.colPrimary : Theme.c.colLayer1Border)

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: button.radius
        color: button.primary ? Theme.c.colPrimaryActive
            : (button.selected ? Theme.c.colPrimaryContainerActive
                : Theme.c.colLayer1Active)
        rippleEnabled: button.enabled
    }

    RowLayout {
        id: buttonRow
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        Icon {
            visible: button.icon !== ""
            name: button.icon
            size: button.iconSize
            color: button.primary ? Theme.c.colOnPrimary
                : button.selected ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer0
        }

        Text {
            visible: button.text !== ""
            text: button.text
            color: button.primary ? Theme.c.colOnPrimary
                : button.selected ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer0
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    MouseArea {
        id: buttonMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => ripple.fire(mouse.x, mouse.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: {
            button.forceActiveFocus()
            button.clicked()
            button.activated()
        }
    }

    Keys.onReturnPressed: button.activated()
    Keys.onEnterPressed: button.activated()
    Keys.onSpacePressed: button.activated()
}
