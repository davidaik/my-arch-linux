import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings subsection — dots-hyprland ContentSubsection (D-189, D-193,
// D-219). Label plus optional info icon tooltip over a 2 px column.
ColumnLayout {
    id: root

    property string title: ""
    property string tooltip: ""
    default property alias contentData: sectionContent.data

    Layout.fillWidth: true
    Layout.topMargin: Tokens.settingsSubsectionTopMargin
    spacing: Tokens.settingsSubsectionSpacing

    RowLayout {
        spacing: Tokens.gapSmall
        ContentSubsectionLabel {
            visible: root.title && root.title.length > 0
            text: root.title
        }
        MaterialSymbol {
            visible: root.tooltip && root.tooltip.length > 0
            text: "info"
            iconSize: Tokens.fontSizeLarge
            color: Theme.c.colSubtext

            MouseArea {
                id: infoMouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.WhatsThisCursor
            }
            StyledToolTip {
                extraVisibleCondition: false
                alternativeVisibleCondition: infoMouseArea.containsMouse
                text: root.tooltip
            }
        }
        Item { Layout.fillWidth: true }
    }

    ColumnLayout {
        id: sectionContent
        Layout.fillWidth: true
        spacing: Tokens.settingsSubsectionSpacing
    }
}
