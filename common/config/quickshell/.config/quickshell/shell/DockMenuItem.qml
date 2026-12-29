import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Row in the dock's right-click menu (DOCK-4, Phase 8, D-147): leading icon
// and label at the 44 px touch height with the shared hover highlight. The
// `hovered` alias lets the dock keep itself revealed while the pointer is on
// the menu (auto-hide, DOCK-1).
Rectangle {
    id: row

    property string icon: ""
    property string title: ""
    property bool rowEnabled: true
    readonly property bool hovered: rowMouse.containsMouse

    signal clicked()

    implicitWidth: Tokens.dockMenuWidth - Tokens.gapSmall * 2
    implicitHeight: Tokens.touchTarget
    opacity: rowEnabled ? 1 : 0.45
    radius: Tokens.radiusSmall
    color: rowMouse.containsMouse && rowEnabled ? Theme.c.colLayer1Hover : "transparent"

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: row.rowEnabled
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapMedium

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: row.icon
            size: Tokens.iconSize
            color: Theme.c.colOnLayer1
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: row.title
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
