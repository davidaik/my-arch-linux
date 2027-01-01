import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Titled list of foldable SettingsGroup items that stand close together on a
// page with normal group spacing (D-341).
ColumnLayout {
    id: list

    property string title: ""
    property bool available: true

    readonly property var holder: parent
    readonly property var settingsPage: holder && holder.settingsPage ? holder.settingsPage : null
    readonly property bool searching: settingsPage !== null && settingsPage.searching
    readonly property int matchCount: {
        var n = 0
        for (var i = 0; i < children.length; i++)
            n += children[i].matchCount || 0
        return n
    }

    visible: searching ? matchCount > 0 : available
    Layout.fillWidth: true
    spacing: searching ? Tokens.settingsGroupSpacing : Tokens.settingsFoldSpacing

    StyledText {
        visible: !list.searching && list.title !== ""
        Layout.leftMargin: Tokens.settingsItemPadX
        Layout.bottomMargin: 2
        text: list.title
        color: Theme.c.colPrimary
        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
        font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
    }
}
