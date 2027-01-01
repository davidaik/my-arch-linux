import QtQuick
import QtQuick.Layouts
import "shared/Tokens.js" as Tokens

// One page of the Settings window (D-316). While a search is active every page
// with a match is shown at once, so the results are the real controls.
ColumnLayout {
    id: page

    // { key, title, icon, sides } from the page list.
    required property var category
    property string currentKey: ""
    readonly property string pageKey: category.key
    readonly property string title: category.title
    readonly property string icon: category.icon
    // Lower-case search text; empty when not searching.
    property string query: ""
    readonly property var settingsPage: page
    readonly property bool searching: query !== ""
    readonly property int matchCount: {
        var n = 0
        for (var i = 0; i < page.children.length; i++)
            n += page.children[i].matchCount || 0
        return n
    }

    signal openRequested(var group)

    visible: page.query !== "" ? page.matchCount > 0 : page.currentKey === page.pageKey
    Layout.fillWidth: true
    spacing: Tokens.settingsGroupSpacing
}
