import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland sidebarLeft/translator LanguageSelectorButton (D-214): a
// RippleButton with colLayer2 background, 15 px label, 5 px start margin and
// a 22 px arrow_drop_down symbol, sized with the Basic Button padding (8 px
// horizontal, 6 px vertical).
Rectangle {
    id: languageSelectorButton

    property string displayText: ""
    signal clicked()

    implicitWidth: languageContent.implicitWidth + 16
    implicitHeight: languageContent.implicitHeight + 12
    radius: Tokens.radiusSmall
    color: languageMouse.pressed ? Theme.c.colLayer1Active
        : languageMouse.containsMouse ? Theme.c.colLayer1Hover
        : Theme.c.colLayer2

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: languageRipple
        anchors.fill: parent
        radius: languageSelectorButton.radius
        color: Theme.c.colLayer1Active
        rippleEnabled: languageSelectorButton.enabled
    }

    Item {
        id: languageContent
        anchors.centerIn: parent
        implicitWidth: languageRow.implicitWidth
        implicitHeight: languageText.implicitHeight

        RowLayout {
            id: languageRow
            anchors.centerIn: parent
            spacing: 0

            Text {
                id: languageText
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: 5
                text: languageSelectorButton.displayText
                color: Theme.c.colOnLayer2
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
            Icon {
                Layout.alignment: Qt.AlignVCenter
                name: "arrow_drop_down"
                size: Tokens.fontSizeHuge
                color: Theme.c.colOnLayer2
            }
        }
    }

    MouseArea {
        id: languageMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: languageSelectorButton.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => languageRipple.fire(mouse.x, mouse.y)
        onReleased: languageRipple.release()
        onCanceled: languageRipple.release()
        onClicked: languageSelectorButton.clicked()
    }
}
