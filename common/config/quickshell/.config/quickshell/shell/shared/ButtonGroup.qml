import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Horizontal button group container — dots-hyprland ButtonGroup (D-219).
// Hosts GroupButton children in a RowLayout, exposing the clicked index for
// the bounce animation and reporting its content width.
Rectangle {
    id: root

    default property alias groupData: rowLayout.data
    property alias uniformCellSizes: rowLayout.uniformCellSizes
    property real spacing: Tokens.gapSmall
    property real padding: 0
    property alias clickIndex: rowLayout.clickIndex
    property alias childrenCount: rowLayout.childrenCount

    readonly property real contentWidth: {
        var total = 0
        for (var i = 0; i < rowLayout.children.length; ++i) {
            var child = rowLayout.children[i]
            if (!child.visible)
                continue
            total += child.baseWidth !== undefined
                ? child.baseWidth
                : (child.implicitWidth !== undefined ? child.implicitWidth
                    : child.width)
        }
        return total + rowLayout.spacing * Math.max(0, rowLayout.children.length - 1)
    }

    topLeftRadius: rowLayout.children.length > 0
        ? (rowLayout.children[0].radius + padding) : Tokens.radiusSmall
    bottomLeftRadius: topLeftRadius
    topRightRadius: rowLayout.children.length > 0
        ? (rowLayout.children[rowLayout.children.length - 1].radius + padding)
        : Tokens.radiusSmall
    bottomRightRadius: topRightRadius

    color: "transparent"
    width: contentWidth + padding * 2
    implicitHeight: rowLayout.implicitHeight + padding * 2
    implicitWidth: contentWidth + padding * 2

    children: [RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: root.spacing
        property int clickIndex: -1
        property int childrenCount: children.length
    }]
}
