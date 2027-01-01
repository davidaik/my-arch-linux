import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Toggle tile of a SettingsTileRow (D-316): round when off, squarer when on.
MorphButton {
    id: tile

    property string icon: ""
    property string text: ""
    property bool checked: false

    signal toggled(bool value)

    Layout.fillWidth: true
    implicitHeight: 56
    leftRadius: checked ? Tokens.controlRadiusOn : height / 2
    color: checked ? Theme.c.colPrimary : Theme.c.colSettingsField
    contentColor: checked ? Theme.c.colOnPrimary : Theme.c.colOnSurface
    onClicked: toggled(!checked)

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 12

        Icon {
            name: tile.icon
            size: Tokens.iconSizeLarge
            fill: tile.checked ? 1 : 0
            color: tile.contentColor
        }
        Text {
            Layout.fillWidth: true
            text: tile.text
            elide: Text.ElideRight
            color: tile.contentColor
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightEmphasized
            textFormat: Text.PlainText
        }
    }
}
