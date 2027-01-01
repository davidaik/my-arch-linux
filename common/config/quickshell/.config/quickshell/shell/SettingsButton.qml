import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Filled button of the Settings window (D-316); `tonal` for a quieter one.
MorphButton {
    id: button

    property string text: ""
    property string icon: ""
    property bool tonal: false

    implicitHeight: Tokens.settingsActionHeight
    implicitWidth: buttonRow.implicitWidth + 44
    color: tonal ? Theme.c.colSecondaryContainer : Theme.c.colPrimary
    contentColor: tonal ? Theme.c.colOnSecondaryContainer : Theme.c.colOnPrimary

    Row {
        id: buttonRow
        anchors.centerIn: parent
        spacing: 8

        Icon {
            visible: button.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: button.icon
            color: button.contentColor
        }
        Text {
            visible: button.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            color: button.contentColor
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightEmphasized
            textFormat: Text.PlainText
        }
    }
}
