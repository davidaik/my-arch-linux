import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland NoticeBox (D-189): 17 px radius PrimaryContainer card with
// 8 px margins/spacing, a 22 px info symbol on top and onPrimaryContainer
// text over a row of actions (declare ConfigButton etc. as children).
Rectangle {
    id: root

    property string icon: "info"
    property alias text: noticeText.text
    default property alias contentData: actionRow.data

    Layout.fillWidth: true
    radius: Tokens.settingsNoticeRadius
    color: Theme.c.colPrimaryContainer
    implicitWidth: mainRow.implicitWidth + Tokens.settingsNoticePadding * 2
    implicitHeight: mainRow.implicitHeight + Tokens.settingsNoticePadding * 2

    RowLayout {
        id: mainRow
        anchors.fill: parent
        anchors.margins: Tokens.settingsNoticePadding
        spacing: Tokens.settingsNoticeSpacing

        Icon {
            Layout.alignment: Qt.AlignTop
            name: root.icon
            size: Tokens.settingsNoticeIconSize
            color: Theme.c.colOnPrimaryContainer
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.settingsSectionContentSpacing

            Text {
                id: noticeText
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.c.colOnPrimaryContainer
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            RowLayout {
                id: actionRow
                Layout.fillWidth: true
                spacing: Tokens.gapSmall
            }
        }
    }
}
