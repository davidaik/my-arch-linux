import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Several on/off settings that belong together, as a grid of SettingsTile
// (D-316).
SettingsRow {
    id: root

    default property alias tiles: grid.data

    keywords: {
        var words = []
        for (var i = 0; i < grid.children.length; i++)
            words.push(String(grid.children[i].text || ""))
        return words.join(" ")
    }

    below: GridLayout {
        id: grid
        Layout.fillWidth: true
        columns: root.width < Tokens.settingsInlineMinWidth ? 2 : 3
        columnSpacing: 8
        rowSpacing: 8
        uniformCellWidths: true
    }
}
