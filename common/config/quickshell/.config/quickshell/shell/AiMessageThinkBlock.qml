import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Collapsible reasoning block (<think>…</think>), collapsed by default
// (dots-hyprland aiChat/MessageThinkBlock.qml, D-215).
ColumnLayout {
    id: root

    property string segmentContent: ""
    property var messageData: {}
    property bool completed: false
    property bool collapsed: true
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property bool editing: false

    Layout.fillWidth: true
    spacing: Tokens.gapTiny

    Rectangle { // Header
        Layout.fillWidth: true
        radius: Tokens.radiusSmall
        color: Theme.c.colSurfaceContainerHighest
        implicitHeight: headerRow.implicitHeight + Tokens.gapSmall * 2

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.collapsed = !root.collapsed
        }

        RowLayout {
            id: headerRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Tokens.gapMedium
            anchors.rightMargin: Tokens.gapMedium
            spacing: Tokens.gapMedium

            Icon {
                name: "linked_services"
                size: Tokens.fontSizeLarge
                color: Theme.c.colOnLayer1
            }
            Text {
                Layout.fillWidth: true
                text: root.completed ? "Thought" : "Thinking..."
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                textFormat: Text.PlainText
            }
            Icon {
                name: "keyboard_arrow_down"
                size: Tokens.fontSizeLarge
                color: Theme.c.colOnLayer1
                rotation: root.collapsed ? 0 : 180
            }
        }
    }

    Rectangle {
        visible: !root.collapsed
        Layout.fillWidth: true
        radius: Tokens.radiusSmall
        color: Theme.c.colLayer2
        implicitHeight: textBlock.implicitHeight + Tokens.gapSmall * 2

        AiMessageTextBlock {
            id: textBlock
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.gapSmall
            segmentContent: root.segmentContent
            renderMarkdown: root.renderMarkdown
            enableMouseSelection: root.enableMouseSelection
            messageData: root.messageData
            editing: root.editing
        }
    }
}
