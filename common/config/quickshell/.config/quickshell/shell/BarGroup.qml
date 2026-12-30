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
    default property alias items: gridLayout.children

    implicitWidth: gridLayout.implicitWidth + padding * 2
    implicitHeight: Tokens.barHeight

    Rectangle {
        id: background
        anchors {
            fill: parent
            topMargin: Tokens.barGroupInset
            bottomMargin: Tokens.barGroupInset
        }
        color: Theme.c.colLayer1
        radius: Tokens.radiusSmall
    }

    GridLayout {
        id: gridLayout
        columns: -1
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
            right: parent.right
            margins: root.padding
        }
        columnSpacing: Tokens.barGroupGap
        rowSpacing: Tokens.gapMedium
    }
}
