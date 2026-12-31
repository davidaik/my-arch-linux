import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Description of the selected slash-command suggestion, with keycap hints
// (dots-hyprland sidebarLeft/DescriptionBox.qml, D-215).
Rectangle {
    id: root

    property string text: ""
    property bool showArrows: true
    property bool showTab: true

    visible: text.length > 0
    Layout.fillWidth: true
    implicitHeight: descriptionRow.implicitHeight + Tokens.gapSmall * 2
    radius: Tokens.radiusVerySmall
    color: Theme.c.colLayer2
    clip: true

    RowLayout {
        id: descriptionRow
        anchors {
            fill: parent
            leftMargin: Tokens.gapMedium
            rightMargin: Tokens.gapMedium
        }
        spacing: Tokens.gapTiny * 2

        Text {
            Layout.fillWidth: true
            text: root.text
            wrapMode: Text.Wrap
            color: Theme.c.colOnLayer2
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
        KeyCap {
            visible: root.showArrows
            key: "↑"
        }
        KeyCap {
            visible: root.showArrows
            key: "↓"
        }
        Text {
            visible: root.showArrows && root.showTab
            text: "or"
            color: Theme.c.colOnLayer2
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            textFormat: Text.PlainText
        }
        KeyCap {
            visible: root.showTab
            key: "Tab"
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
