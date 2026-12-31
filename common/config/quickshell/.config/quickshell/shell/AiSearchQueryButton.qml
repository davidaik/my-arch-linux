import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Chip for a web search query the model ran (dots-hyprland
// aiChat/SearchQueryButton.qml, D-215). Opens the configured search engine.
Rectangle {
    id: root

    property string query: ""

    implicitHeight: 30
    implicitWidth: chipRow.implicitWidth + Tokens.gapMedium * 2
    radius: Tokens.radiusVerySmall
    color: Theme.c.colSurfaceContainerHighest
    border.width: Tokens.borderWidth
    border.color: Theme.c.colOutlineVariant

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            var url = ShellSettings.searchEngineBaseUrl + root.query
            for (var i = 0; i < (ShellSettings.searchExcludedSites || []).length; i++)
                url += " -site:" + ShellSettings.searchExcludedSites[i]
            Qt.openUrlExternally(url)
            ShellState.closeSidebarLeft()
        }
    }

    RowLayout {
        id: chipRow
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        Icon {
            name: "search"
            size: Tokens.fontSizeSmall
            color: Theme.c.colOnLayer1
        }
        Text {
            text: root.query
            elide: Text.ElideRight
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            textFormat: Text.PlainText
        }
    }
}
