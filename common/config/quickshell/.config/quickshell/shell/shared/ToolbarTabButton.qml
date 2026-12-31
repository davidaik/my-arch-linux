import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Toolbar tab button — dots-hyprland ToolbarTabButton (D-219).
// 40 px pill with a 22 px symbol and label; selected tab uses primary
// container hover colours supplied by the parent bar.
RippleButton {
    id: root

    required property string materialSymbol
    required property bool current
    horizontalPadding: 10

    implicitHeight: 40
    implicitWidth: implicitContentWidth + horizontalPadding * 2
    buttonRadius: height / 2

    colBackground: Tokens.withAlpha(Theme.c.colSurfaceContainer, 0)
    colBackgroundHover: Tokens.withAlpha(Theme.c.colOnSurface, current ? 0 : 0.05)
    colRipple: Tokens.withAlpha(Theme.c.colOnSurface, 0.05)

    contentItem: Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            iconSize: 22
            text: root.materialSymbol
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
        }
    }
}
