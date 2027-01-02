pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "shared"
import "shared/Tokens.js" as Tokens

// Search results in sections, for both launcher styles (D-354). The best match
// is drawn by the style itself (`hero`: a component with `entry`, `selected`).
ListView {
    id: list

    required property var launcher
    property Component hero: null
    property real fontSize: Tokens.fontSizeNormal

    // Heading and place in its group for every result.
    readonly property var marks: {
        var all = launcher.hero ? [{ title: "", hero: true }] : []
        for (var section of launcher.sections)
            section.entries.forEach((entry, i) => all.push({
                title: i === 0 ? section.title : "",
                start: i === 0,
                first: i === 0,
                last: i === section.entries.length - 1
            }))
        return all
    }

    function rowAt(index) {
        return itemAtIndex(index)?.target || null
    }
    function reveal(index) {
        if (index === 0)
            positionViewAtBeginning()
        else
            positionViewAtIndex(index, ListView.Contain)
    }

    clip: true
    spacing: 3
    boundsBehavior: Flickable.StopAtBounds
    model: launcher.browsing ? [] : launcher.results
    ScrollBar.vertical: StyledScrollBar {}

    delegate: Column {
        id: cell

        required property var modelData
        required property int index
        readonly property var mark: list.marks[index] || ({})
        readonly property bool selected: !list.launcher.inRecent
            && list.launcher.selectedIndex === index
        readonly property Item target: body

        width: ListView.view ? ListView.view.width : 0

        LauncherSectionLabel {
            visible: !!cell.mark.title
            topPadding: cell.index > 0 ? 9 : 0
            bottomPadding: 5
            text: String(cell.mark.title || "")
        }
        // Space between groups without a heading.
        Item {
            visible: !!cell.mark.start && !cell.mark.title && cell.index > 0
            width: 1
            height: 9
        }
        Loader {
            id: body
            width: parent.width
            sourceComponent: cell.mark.hero ? heroComponent : rowComponent

            Component {
                id: heroComponent
                Loader {
                    sourceComponent: list.hero
                    onLoaded: {
                        item.entry = Qt.binding(() => cell.modelData)
                        item.selected = Qt.binding(() => cell.selected)
                    }
                }
            }
            Component {
                id: rowComponent
                LauncherResultRow {
                    model: list.launcher
                    entry: cell.modelData
                    selected: cell.selected
                    first: !!cell.mark.first
                    last: !!cell.mark.last
                    fontSize: list.fontSize
                }
            }
        }
    }

    // A mode without anything to show yet.
    Column {
        visible: list.count === 0 && !list.launcher.browsing
        anchors.centerIn: parent
        spacing: 10

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: ({ windows: "select_window", clipboard: "content_paste_off", math: "calculate",
                shell: "terminal", web: "travel_explore" })[list.launcher.mode] || "search_off"
            size: 40
            color: Theme.c.colPrimary
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ({ math: "Type a calculation", shell: "Type a command", web: "Type what to search for",
                windows: "No open windows" })[list.launcher.mode] || "Nothing found"
            color: Theme.c.colOnSurfaceVariant
            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
        }
    }
}
