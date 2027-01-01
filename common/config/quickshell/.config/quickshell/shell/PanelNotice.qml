import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Inline error of the Wi-Fi and Bluetooth panels (D-340), hidden while `text`
// is empty.
Rectangle {
    id: root

    property alias text: label.text

    visible: text !== ""
    width: parent ? parent.width : 0
    implicitHeight: Math.max(icon.height, label.implicitHeight) + Tokens.panelCardPad * 2
    radius: Tokens.settingsGroupRadius
    color: Theme.c.colErrorContainer

    Icon {
        id: icon
        x: Tokens.gapLarge
        anchors.verticalCenter: parent.verticalCenter
        name: "error"
        size: Tokens.iconSizeLarge
        fill: 1
        color: Theme.c.colOnErrorContainer
    }
    StyledText {
        id: label
        anchors {
            left: icon.right
            right: parent.right
            leftMargin: Tokens.panelRowGap
            rightMargin: Tokens.gapLarge
            verticalCenter: parent.verticalCenter
        }
        wrapMode: Text.Wrap
        color: Theme.c.colOnErrorContainer
        font.family: Tokens.fontMain
    }
}
