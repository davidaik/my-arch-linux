import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Base row of a SettingsGroup (D-316): icon, label, description and a control
// at the end (default slot) or below (`below`). It rounds the outer corners of
// its group and hides itself when a search does not match.
Rectangle {
    id: row

    readonly property bool settingsRow: true
    property string icon: ""
    property string text: ""
    property string description: ""
    // Extra search words, for example the names of the choices.
    property string keywords: ""
    // False for a row that is a copy of one on another page.
    property bool searchable: true
    property bool available: true
    // False hides the row, for options of a choice that is not selected.
    property bool relevant: true
    property bool stacked: below.length > 0
    property bool clickable: false
    default property alias trailing: trailingSlot.data
    property alias below: belowSlot.data

    readonly property var holder: parent
    readonly property var group: holder && holder.settingsGroup ? holder.settingsGroup : null
    readonly property string query: group ? group.query : ""
    readonly property bool matches: {
        if (!searchable)
            return false
        var haystack = (text + " " + description + " " + keywords + " "
            + (group ? group.title : "")).toLowerCase()
        return query.split(/\s+/).every(word => haystack.indexOf(word) >= 0)
    }
    readonly property bool shown: relevant && (query === "" || matches)
    readonly property bool usable: available && (!group || group.available)
    readonly property string shownDescription: group && !group.available && query !== ""
        ? group.unavailableText : description
    readonly property var groupRows: group ? group.shownRows : []
    readonly property bool first: groupRows.length > 0 && groupRows[0] === row
        && !(group.foldable && !group.searching)
    readonly property bool last: groupRows.length > 0
        && groupRows[groupRows.length - 1] === row

    signal clicked()

    // Plain text, or rich text with the first search word marked.
    function marked(value) {
        var word = query.split(/\s+/)[0]
        var at = word === "" ? -1 : value.toLowerCase().indexOf(word)
        if (at < 0)
            return escaped(value)
        return escaped(value.slice(0, at)) + "<span style=\"background-color:"
            + Theme.c.colPrimaryContainer + ";color:" + Theme.c.colOnPrimaryContainer + "\">"
            + escaped(value.slice(at, at + word.length)) + "</span>"
            + escaped(value.slice(at + word.length))
    }
    function escaped(value) {
        return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    visible: shown
    enabled: usable
    Layout.fillWidth: true
    implicitHeight: Math.max(Tokens.settingsItemHeight, content.implicitHeight
        + 2 * (stacked ? Tokens.settingsItemStackedPadY : Tokens.settingsItemPadY))
    topLeftRadius: first ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    bottomRightRadius: bottomLeftRadius
    color: group ? group.rowColor : Theme.c.colSettingsRow

    Rectangle {
        anchors.fill: parent
        topLeftRadius: row.topLeftRadius
        topRightRadius: row.topRightRadius
        bottomLeftRadius: row.bottomLeftRadius
        bottomRightRadius: row.bottomRightRadius
        color: Theme.c.colOnSurface
        opacity: !row.clickable ? 0 : rowMouse.pressed ? Tokens.statePressOpacity
            : (rowMouse.containsMouse ? Tokens.stateHoverOpacity : 0)
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        enabled: row.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: Tokens.settingsItemPadX
            rightMargin: Tokens.settingsItemPadX
            verticalCenter: parent.verticalCenter
        }
        spacing: 12
        opacity: row.usable ? 1 : 0.45

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.settingsItemGap

            Icon {
                name: row.icon
                size: Tokens.settingsItemIconSize
                color: Theme.c.colOnSurfaceVariant
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: row.query === "" ? row.text : row.marked(row.text)
                    textFormat: row.query === "" ? Text.PlainText : Text.RichText
                    wrapMode: Text.Wrap
                    color: Theme.c.colOnSurface
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
                }
                StyledText {
                    visible: row.shownDescription !== ""
                    Layout.fillWidth: true
                    text: row.query === "" ? row.shownDescription : row.marked(row.shownDescription)
                    textFormat: row.query === "" ? Text.PlainText : Text.RichText
                    wrapMode: Text.Wrap
                    color: Theme.c.colOnSurfaceVariant
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall - 1)
                }
            }
            RowLayout {
                id: trailingSlot
                visible: children.length > 0
                spacing: 8
            }
        }
        ColumnLayout {
            id: belowSlot
            visible: row.stacked
            Layout.fillWidth: true
            spacing: 8
        }
    }
}
