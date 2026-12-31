import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland GroupButton (D-214): square text-canvas action button with a
// 19 px Material symbol, transparent background, layer1 hover/active and 6 px
// vertical padding.
Rectangle {
    id: groupButton

    property string iconName: ""
    property color iconColor: Theme.c.colOnLayer1
    signal clicked()

    implicitHeight: groupIcon.implicitHeight + 12
    implicitWidth: implicitHeight
    radius: Tokens.radiusSmall
    color: groupMouse.pressed ? Theme.c.colLayer1Active
        : groupMouse.containsMouse ? Theme.c.colLayer1Hover
        : "transparent"

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: groupRipple
        anchors.fill: parent
        radius: groupButton.radius
        color: Theme.c.colLayer1Active
        rippleEnabled: groupButton.enabled
    }

    Icon {
        id: groupIcon
        anchors.centerIn: parent
        name: groupButton.iconName
        size: Tokens.fontSizeLarger
        color: groupButton.iconColor
    }

    MouseArea {
        id: groupMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: groupButton.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => groupRipple.fire(mouse.x, mouse.y)
        onReleased: groupRipple.release()
        onCanceled: groupRipple.release()
        onClicked: groupButton.clicked()
    }
}
