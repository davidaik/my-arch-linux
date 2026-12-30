import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland RippleButtonWithIcon (D-189): 35 px layer-2 button with a
// 19 px symbol and 15 px label in colOnSecondaryContainer, 12 px radius.
// `flat` renders transparent on a PrimaryContainer surface (NoticeBox
// actions) with primary-container state colours and onPrimaryContainer text.
Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property bool flat: false

    signal clicked()

    implicitWidth: contentRow.implicitWidth + Tokens.settingsButtonPadH * 2
    implicitHeight: Tokens.settingsButtonHeight
    radius: Tokens.radiusSmall
    color: buttonMouse.pressed
        ? (root.flat ? Theme.c.colPrimaryContainerActive : Theme.c.colLayer2Active)
        : buttonMouse.containsMouse
            ? (root.flat ? Theme.c.colPrimaryContainerHover : Theme.c.colLayer2Hover)
            : (root.flat ? "transparent" : Theme.c.colLayer2)
    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    RowLayout {
        id: contentRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.settingsButtonPadH
        anchors.rightMargin: Tokens.settingsButtonPadH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall

        Icon {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignVCenter
            name: root.icon
            size: Tokens.settingsChoiceIconSize
            color: root.flat ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSecondaryContainer
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            color: root.flat ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSecondaryContainer
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    MouseArea {
        id: buttonMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
