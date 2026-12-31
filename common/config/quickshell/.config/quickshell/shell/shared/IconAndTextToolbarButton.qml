import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Toolbar button with symbol and label — dots-hyprland
// IconAndTextToolbarButton (D-219).
ToolbarButton {
    id: root

    required property string iconText

    colBackgroundToggled: Theme.c.colSecondaryContainer
    colBackgroundToggledHover: Theme.c.colSecondaryContainerHover
    colRippleToggled: Theme.c.colSecondaryContainerActive
    property color colText: toggled ? Theme.c.colOnSecondaryContainer
        : Theme.c.colOnSurfaceVariant

    contentItem: Row {
        anchors.centerIn: parent
        spacing: 4

        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            iconSize: 22
            text: root.iconText
            color: root.colText
        }
        StyledText {
            visible: root.iconText.length > 0 && root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            color: root.colText
            text: root.text
        }
    }
}
