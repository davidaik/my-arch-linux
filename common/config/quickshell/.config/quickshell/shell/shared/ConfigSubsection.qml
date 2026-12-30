import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings subsection (dots-hyprland ContentSubsection, D-189, D-193): a small
// colSubtext label with a 2 px-spaced column of controls underneath, plus the
// dots `tooltip` info icon (info symbol in colSubtext, WhatsThis cursor,
// hover tooltip) when a description is provided.
ColumnLayout {
    id: root

    property string title: ""
    property string tooltip: ""
    default property alias contentData: subsectionContent.data

    Layout.fillWidth: true
    Layout.topMargin: Tokens.settingsSubsectionTopMargin
    spacing: Tokens.settingsSubsectionSpacing

    RowLayout {
        Layout.fillWidth: true
        // D-199: flush left so subsection labels align with section headings
        // and option rows.
        spacing: Tokens.gapSmall

        Text {
            text: root.title
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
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
        id: subsectionContent
        Layout.fillWidth: true
        spacing: Tokens.settingsSubsectionSpacing
    }
}
