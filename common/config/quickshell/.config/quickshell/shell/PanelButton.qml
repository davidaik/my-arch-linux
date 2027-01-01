import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Icon and label button of the Wi-Fi and Bluetooth panels (D-340). Buttons in
// a row are connected like the power profiles: set `first` and `last`.
MorphButton {
    id: root

    property string icon: ""
    property string text: ""
    property bool busy: false
    property bool first: true
    property bool last: true

    implicitHeight: Tokens.panelButtonHeight
    implicitWidth: content.implicitWidth + Tokens.gapLarge * 2
    leftRadius: first ? height / 2 : Tokens.controlRadiusInner
    rightRadius: last ? height / 2 : Tokens.controlRadiusInner
    color: Theme.c.colSecondaryContainer
    contentColor: Theme.c.colOnSecondaryContainer
    opacity: interactive ? 1 : 0.45

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Tokens.gapSmall + Tokens.gapTiny

        PanelSpinner {
            visible: root.busy
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: Tokens.iconSize
            color: "transparent"
            shapeColor: root.contentColor
        }
        Icon {
            visible: !root.busy && root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: Tokens.iconSize
            color: root.contentColor
        }
        StyledText {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.contentColor
            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
        }
    }
}
