import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Bar group panel (dots-hyprland BarGroup, D-170): 40 px tall, a layer-1
// rounded rectangle inset 4 px top/bottom (so 32 px high, radius 12), items laid
// out in a row with 5 px padding and 4 px column spacing.
Item {
    id: root

    property real padding: Tokens.barGroupPadding
    // Vertical group for the left/right bar layout (D-195): 40 px wide, items
    // stacked in one column, inset 4 px left/right instead of top/bottom.
    property bool vertical: false
    default property alias items: gridLayout.children

    implicitWidth: vertical ? Tokens.barHeight : gridLayout.implicitWidth + padding * 2
    implicitHeight: vertical ? gridLayout.implicitHeight + padding * 2 : Tokens.barHeight

    Rectangle {
        id: background
        anchors {
            fill: parent
            topMargin: root.vertical ? 0 : Tokens.barGroupInset
            bottomMargin: root.vertical ? 0 : Tokens.barGroupInset
            leftMargin: root.vertical ? Tokens.barGroupInset : 0
            rightMargin: root.vertical ? Tokens.barGroupInset : 0
        }
        color: ShellSettings.barBorderless ? "transparent" : Theme.c.colLayer1
        radius: Tokens.radiusSmall
    }

    GridLayout {
        id: gridLayout
        columns: root.vertical ? 1 : -1
        width: root.vertical ? gridLayout.implicitWidth
            : parent.width - root.padding * 2
        height: root.vertical ? parent.height - root.padding * 2
            : gridLayout.implicitHeight
        x: root.vertical ? (parent.width - width) / 2 : root.padding
        y: root.vertical ? root.padding : (parent.height - height) / 2
        columnSpacing: Tokens.barGroupGap
        rowSpacing: root.vertical ? Tokens.barGroupGap : Tokens.gapMedium
    }
}
