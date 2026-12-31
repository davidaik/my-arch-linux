import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings page section — dots-hyprland ContentSection (D-189, D-219).
// 23 px leading symbol + 19 px Medium title in colOnSecondaryContainer, then
// a 4 px-spaced column of rows.
ColumnLayout {
    id: root

    property string title: ""
    property string icon: ""
    // D-210: optional info tooltip on the section heading (dots subsections
    // only; kept here for our Overview section).
    property string tooltip: ""
    default property alias contentData: sectionContent.data

    Layout.fillWidth: true
    spacing: Tokens.settingsSectionSpacing

    RowLayout {
        spacing: Tokens.settingsSectionHeaderSpacing

        OptionalMaterialSymbol {
            icon: root.icon
            iconSize: Tokens.settingsSectionIconSize
            visible: root.icon !== ""
        }
        StyledText {
            text: root.title
            font.pixelSize: Theme.fs(Tokens.settingsSectionTitleSize)
            font.weight: Tokens.weightMedium
            color: Theme.c.colOnSecondaryContainer
        }
        MaterialSymbol {
            visible: root.tooltip !== ""
            Layout.alignment: Qt.AlignVCenter
            text: "info"
            iconSize: Tokens.fontSizeLarge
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
    }

    ColumnLayout {
        id: sectionContent
        Layout.fillWidth: true
        spacing: Tokens.settingsSectionContentSpacing
    }
}
