import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Source chip for a grounding annotation (Google Search citation) in an AI
// message (dots-hyprland aiChat/AnnotationSourceButton.qml, D-215).
Rectangle {
    id: root

    property string displayText: ""
    property string url: ""

    implicitHeight: 30
    implicitWidth: chipRow.implicitWidth + Tokens.gapMedium * 2
    radius: Tokens.radiusFull
    color: mouse.containsMouse
        ? Theme.c.colSurfaceContainerHighest
        : Theme.c.colSurfaceContainerHighest
    border.width: Tokens.borderWidth
    border.color: Theme.c.colOutlineVariant

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.url) {
                Qt.openUrlExternally(root.url)
                ShellState.closeSidebarLeft()
            }
        }
    }

    RowLayout {
        id: chipRow
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        Icon {
            name: "link"
            size: Tokens.fontSizeSmall
            color: Theme.c.colOnLayer1
        }
        Text {
            text: root.displayText !== "" ? root.displayText : root.url
            elide: Text.ElideRight
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            textFormat: Text.PlainText
        }
    }
}
