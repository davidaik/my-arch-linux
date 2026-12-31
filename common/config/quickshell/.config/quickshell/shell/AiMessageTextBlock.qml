import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// A text block of an AI message, rendered as Markdown or plain source
// (dots-hyprland aiChat/MessageTextBlock.qml, D-215; LaTeX deferred).
Item {
    id: root

    property string segmentContent: ""
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property var messageData: {}
    property bool editing: false
    property bool done: true

    Layout.fillWidth: true
    implicitHeight: label.implicitHeight

    Text {
        id: label
        anchors.left: parent.left
        anchors.right: parent.right
        text: root.segmentContent
        textFormat: root.renderMarkdown ? Text.MarkdownText : Text.PlainText
        wrapMode: Text.Wrap
        color: root.messageData?.thinking ? Theme.c.colSubtext : Theme.c.colOnLayer1
        linkColor: Theme.c.colPrimary
        font.family: Tokens.fontReading
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        onLinkActivated: (link) => {
            Qt.openUrlExternally(link)
            ShellState.closeSidebarLeft()
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: label.hoveredLink !== ""
            ? Qt.PointingHandCursor
            : (root.enableMouseSelection ? Qt.IBeamCursor : Qt.ArrowCursor)
        onWheel: (wheel) => wheel.accepted = false
    }
}
