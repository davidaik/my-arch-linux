import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Small round icon button used in AI message headers and code block toolbars
// (dots-hyprland aiChat/AiMessageControlButton.qml, D-215).
Rectangle {
    id: root

    property string icon: ""
    property bool activated: false
    property string tooltip: ""

    signal clicked()

    implicitWidth: 30
    implicitHeight: 30
    radius: Tokens.radiusFull
    color: mouse.pressed
        ? Theme.c.colLayer2Active
        : mouse.containsMouse
            ? Theme.c.colLayer2Hover
            : (root.activated ? Theme.c.colSecondaryContainer : "transparent")

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: Tokens.iconSize
        color: root.activated
            ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer1
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    StyledToolTip {
        text: root.tooltip
        alternativeVisibleCondition: mouse.containsMouse
    }
}
