import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// "Caps Lock is on" chip of the Horizon and Cookie window lock screens (IDLE-4,
// D-336).
Rectangle {
    id: root

    required property var surface
    property real fontSize: Theme.fs(Tokens.fontSizeLarge)

    visible: surface.context.capsLockOn
    implicitWidth: row.implicitWidth + fontSize * 1.8
    implicitHeight: row.implicitHeight + fontSize * 0.9
    radius: height / 2
    color: Theme.c.colErrorContainer

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.fontSize * 0.5

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "keyboard_capslock"
            size: Math.round(root.fontSize * 1.2)
            color: Theme.c.colOnErrorContainer
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: "Caps Lock is on"
            color: Theme.c.colOnErrorContainer
            font.pixelSize: root.fontSize
            font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
        }
    }
}
