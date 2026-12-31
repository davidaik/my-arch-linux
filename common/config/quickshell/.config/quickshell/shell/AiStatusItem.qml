import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One item in the AI status pill (dots-hyprland AiChat StatusItem, D-215):
// icon + optional value, with a hover tooltip describing the setting and the
// slash command that changes it.
MouseArea {
    id: root

    property string icon: ""
    property string statusText: ""
    property string description: ""

    hoverEnabled: true
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 0

        Icon {
            name: root.icon
            size: Tokens.fontSizeHuge
            color: Theme.c.colSubtext
        }
        Text {
            visible: root.statusText !== ""
            text: root.statusText
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            textFormat: Text.PlainText
        }
    }

    StyledToolTip {
        text: root.description
        alternativeVisibleCondition: root.containsMouse
    }
}
