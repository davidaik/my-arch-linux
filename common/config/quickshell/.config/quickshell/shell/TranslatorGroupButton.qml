import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland GroupButton (D-214, D-219): wrapper over the shared GroupButton
// with a 19 px Material symbol, transparent background and layer-1 hover.
GroupButton {
    id: groupButton

    property string iconName: ""
    property color iconColor: Theme.c.colOnLayer1

    bounce: false
    horizontalPadding: 6
    verticalPadding: 6
    buttonRadius: Tokens.radiusSmall
    buttonRadiusPressed: Tokens.radiusSmall
    implicitWidth: implicitHeight
    implicitHeight: contentItem.implicitHeight + 12

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        text: groupButton.iconName
        iconSize: Tokens.fontSizeLarger
        color: groupButton.iconColor
    }
}
