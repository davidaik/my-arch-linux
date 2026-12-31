import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Vertical button group container — dots-hyprland VerticalButtonGroup
// (D-219). Hosts GroupButton children in a ColumnLayout.
Rectangle {
    id: root

    default property alias content: columnLayout.data
    property real spacing: Tokens.gapSmall
    property real padding: 0
    property alias clickIndex: columnLayout.clickIndex

    readonly property real contentHeight: {
        var total = 0
        for (var i = 0; i < columnLayout.children.length; ++i) {
            var child = columnLayout.children[i]
            total += child.baseHeight !== undefined
                ? child.baseHeight
                : (child.implicitHeight !== undefined ? child.implicitHeight
                    : child.height)
        }
        return total + columnLayout.spacing * Math.max(0, columnLayout.children.length - 1)
    }

    topLeftRadius: columnLayout.children.length > 0
        ? (columnLayout.children[0].radius + padding) : Tokens.radiusSmall
    topRightRadius: topLeftRadius
    bottomLeftRadius: columnLayout.children.length > 0
        ? (columnLayout.children[columnLayout.children.length - 1].radius + padding)
        : Tokens.radiusSmall
    bottomRightRadius: bottomLeftRadius

    color: "transparent"
    height: contentHeight + padding * 2
    implicitWidth: columnLayout.implicitWidth + padding * 2
    implicitHeight: contentHeight + padding * 2

    children: [ColumnLayout {
        id: columnLayout
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: root.spacing
        property int clickIndex: -1
    }]
}
