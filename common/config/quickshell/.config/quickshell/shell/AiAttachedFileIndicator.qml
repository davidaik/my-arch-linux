import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Shows the file attached to the next (or a past) AI message, with a remove
// button in the input area (dots-hyprland aiChat/AttachedFileIndicator.qml,
// D-215; inline image preview omitted).
Rectangle {
    id: root

    signal remove()
    property string filePath: ""
    property bool canRemove: true

    visible: filePath !== ""
    radius: Tokens.radiusSmall
    color: Theme.c.colLayer2
    implicitHeight: visible ? content.implicitHeight + Tokens.gapMedium * 2 : 0

    RowLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.gapMedium
        anchors.rightMargin: Tokens.gapMedium
        spacing: Tokens.gapSmall

        Icon {
            name: "attach_file"
            size: Tokens.fontSizeHuge
            color: Theme.c.colOnLayer1
        }
        Text {
            Layout.fillWidth: true
            text: root.filePath
            elide: Text.ElideMiddle
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMono
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            textFormat: Text.PlainText
        }
        AiMessageControlButton {
            visible: root.canRemove
            icon: "close"
            tooltip: "Detach file"
            onClicked: root.remove()
        }
    }
}
