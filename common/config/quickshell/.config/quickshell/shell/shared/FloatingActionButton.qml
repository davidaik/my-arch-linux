import QtQuick
import "Tokens.js" as Tokens

// Material 3 floating action button — dots-hyprland FloatingActionButton
// (D-219). 56 px primary-container pill with a 26 px symbol and an optional
// revealed label when `expanded`.
RippleButton {
    id: root

    property string iconText: "add"
    property bool expanded: false
    property real baseSize: Tokens.settingsFabSize
    property real elementSpacing: Tokens.gapSmall
    property color colOnBackground: Theme.c.colOnPrimaryContainer

    implicitWidth: expanded
        ? Math.max(contentRowLayout.implicitWidth + 20, baseSize) : baseSize
    implicitHeight: baseSize
    buttonRadius: baseSize / 14 * 4
    colBackground: Theme.c.colPrimaryContainer
    colBackgroundHover: Theme.c.colPrimaryContainerHover
    colRipple: Theme.c.colPrimaryContainerActive

    contentItem: Row {
        id: contentRowLayout
        property real horizontalMargins: (root.baseSize - icon.implicitWidth) / 2
        anchors {
            verticalCenter: parent ? parent.verticalCenter : undefined
            left: parent ? parent.left : undefined
            leftMargin: contentRowLayout.horizontalMargins
        }
        spacing: 0

        MaterialSymbol {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            iconSize: Tokens.settingsFabIconSize
            color: root.colOnBackground
            text: root.iconText
        }
        Loader {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.buttonText && root.buttonText.length > 0
            active: true
            sourceComponent: Revealer {
                visible: root.expanded || implicitWidth > 0
                reveal: root.expanded
                implicitWidth: reveal
                    ? (buttonText.implicitWidth + root.elementSpacing
                        + contentRowLayout.horizontalMargins) : 0
                // Explicit height breaks the childrenRect/anchor binding loop
                // on the vertically centred label (dots' Revealer warns here).
                implicitHeight: buttonText.implicitHeight
                StyledText {
                    id: buttonText
                    anchors {
                        left: parent.left
                        leftMargin: root.elementSpacing
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.buttonText
                    color: Theme.c.colOnPrimaryContainer
                    font.pixelSize: Theme.fs(Tokens.settingsFabLabelSize)
                }
            }
        }
    }
}
