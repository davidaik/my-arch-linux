import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings page section (dots-hyprland ContentSection, D-189): a 23 px
// Material symbol + 19 px Medium title in colOnSecondaryContainer (6 px gap)
// over a 4 px-spaced column of rows, with 6 px between the header and rows.
ColumnLayout {
    id: root

    property string icon: ""
    property string title: ""
    property string tooltip: ""
    default property alias contentData: sectionContent.data

    Layout.fillWidth: true
    spacing: Tokens.settingsSectionSpacing

    RowLayout {
        spacing: Tokens.settingsSectionHeaderSpacing

        Icon {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignVCenter
            name: root.icon
            size: Tokens.settingsSectionIconSize
            color: Theme.c.colOnSecondaryContainer
        }
        Text {
            Layout.alignment: Qt.AlignVCenter
            text: root.title
            color: Theme.c.colOnSecondaryContainer
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.settingsSectionTitleSize)
            font.weight: Tokens.weightMedium
            textFormat: Text.PlainText
        }
        Icon {
            visible: root.tooltip !== ""
            Layout.alignment: Qt.AlignVCenter
            name: "info"
            size: Tokens.fontSizeLarge
            color: Theme.c.colSubtext

            MouseArea {
                id: infoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.WhatsThisCursor
            }
            StyledToolTip {
                text: root.tooltip
                shown: infoMouse.containsMouse
            }
        }
        Item { Layout.fillWidth: true }
    }

    ColumnLayout {
        id: sectionContent
        Layout.fillWidth: true
        spacing: Tokens.settingsSectionContentSpacing
    }
}
