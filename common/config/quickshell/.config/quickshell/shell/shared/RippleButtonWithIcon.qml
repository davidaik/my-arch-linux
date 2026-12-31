import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Ripple button with a leading symbol — dots-hyprland RippleButtonWithIcon
// (D-219). Shows a Material symbol or a Nerd Font glyph, then the main text
// or a caller-supplied `mainContentComponent`.
RippleButton {
    id: root

    property string nerdIcon: ""
    property string materialIcon: ""
    property bool materialIconFill: true
    property string mainText: "Button text"
    property Component mainContentComponent: Component {
        StyledText {
            visible: text !== ""
            text: root.mainText
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            color: Theme.c.colOnSecondaryContainer
        }
    }

    implicitHeight: 35
    horizontalPadding: 10
    buttonRadius: Tokens.radiusSmall
    colBackground: Theme.c.colLayer2
    colBackgroundHover: Theme.c.colLayer2Hover
    colRipple: Theme.c.colLayer2Active

    contentItem: RowLayout {
        spacing: Tokens.gapSmall

        Item {
            Layout.fillWidth: false
            implicitWidth: Math.max(materialIconLoader.implicitWidth,
                nerdIconLoader.implicitWidth)
            implicitHeight: Math.max(materialIconLoader.implicitHeight,
                nerdIconLoader.implicitHeight)

            Loader {
                id: materialIconLoader
                anchors.centerIn: parent
                active: root.nerdIcon.length === 0
                sourceComponent: MaterialSymbol {
                    text: root.materialIcon
                    iconSize: Tokens.fontSizeLarger
                    color: Theme.c.colOnSecondaryContainer
                    fill: root.materialIconFill ? 1 : 0
                }
            }
            Loader {
                id: nerdIconLoader
                anchors.centerIn: parent
                active: root.nerdIcon.length > 0
                sourceComponent: StyledText {
                    text: root.nerdIcon
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                    font.family: Tokens.fontNerd
                    color: Theme.c.colOnSecondaryContainer
                }
            }
        }
        Loader {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: root.mainContentComponent
        }
    }
}
