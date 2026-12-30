import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings subsection (dots-hyprland ContentSubsection, D-189): a small
// colSubtext label with a 2 px-spaced column of controls underneath.
ColumnLayout {
    id: root

    property string title: ""
    default property alias contentData: subsectionContent.data

    Layout.fillWidth: true
    Layout.topMargin: Tokens.settingsSubsectionTopMargin
    spacing: Tokens.settingsSubsectionSpacing

    Text {
        Layout.leftMargin: Tokens.gapTiny
        text: root.title
        color: Theme.c.colSubtext
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    ColumnLayout {
        id: subsectionContent
        Layout.fillWidth: true
        spacing: Tokens.settingsSubsectionSpacing
    }
}
