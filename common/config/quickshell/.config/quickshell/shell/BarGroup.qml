import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Bar group panel (dots-hyprland BarGroup, D-170): 40 px tall, a layer-1
// rounded rectangle inset 4 px top/bottom (so 32 px high, radius 12), items laid
// out in a row with 5 px padding and 4 px column spacing.
// Islands style (D-324): the bar has no surface, so each group is its own
// 40 px layer-0 pill with a border, like the float surface. Compact islands
// (D-331) have the height, radius and padding of a Float group instead.
Item {
    id: root

    property real padding: Tokens.barGroupPadding
    // Padding as an island. The start differs when the first item has more
    // space of its own than the last.
    property real islandPadding: Tokens.barIslandPadding
    property real islandStartPadding: islandPadding
    // The same for compact islands.
    property real compactPadding: padding
    property real compactStartPadding: compactPadding
    // Draws nothing and adds no padding in the other styles, for items that
    // sit directly on the bar there.
    property bool islandOnly: false
    // Pointer over a clickable group; shown on islands only.
    property bool hovered: false
    // Vertical group for the left/right bar layout (D-195): 40 px wide, items
    // stacked in one column, inset 4 px left/right instead of top/bottom.
    property bool vertical: false
    default property alias items: gridLayout.children

    readonly property bool island: Tokens.barIsIslands(ShellState.barStyle)
    readonly property bool compact: ShellState.barCompact
    readonly property real thickness: Tokens.barThickness(compact)
    readonly property real startPadding: compact ? compactStartPadding
        : island ? islandStartPadding
        : (islandOnly ? 0 : padding)
    readonly property real endPadding: compact ? compactPadding
        : island ? islandPadding
        : (islandOnly ? 0 : padding)
    readonly property real inset: island ? 0 : Tokens.barGroupInset

    implicitWidth: vertical ? thickness
        : gridLayout.implicitWidth + startPadding + endPadding
    implicitHeight: vertical ? gridLayout.implicitHeight + startPadding + endPadding
        : thickness

    Rectangle {
        id: background
        visible: root.island || !root.islandOnly
        anchors {
            fill: parent
            topMargin: root.vertical ? 0 : root.inset
            bottomMargin: root.vertical ? 0 : root.inset
            leftMargin: root.vertical ? root.inset : 0
            rightMargin: root.vertical ? root.inset : 0
        }
        color: {
            if (root.island)
                return root.hovered ? Theme.c.colLayer0Hover : Theme.c.colLayer0
            return ShellSettings.barBorderless ? "transparent" : Theme.c.colLayer1
        }
        radius: root.island && !root.compact
            ? Tokens.barIslandRadius : Tokens.radiusSmall
        border.width: root.island && ShellSettings.barBorder
            ? Tokens.borderWidth : 0
        border.color: Theme.c.colLayer0Border

        Behavior on color {
            enabled: root.island
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }

    GridLayout {
        id: gridLayout
        columns: root.vertical ? 1 : -1
        width: root.vertical ? gridLayout.implicitWidth
            : parent.width - root.startPadding - root.endPadding
        height: root.vertical ? parent.height - root.startPadding - root.endPadding
            : gridLayout.implicitHeight
        x: root.vertical ? (parent.width - width) / 2 : root.startPadding
        y: root.vertical ? root.startPadding : (parent.height - height) / 2
        columnSpacing: Tokens.barGroupGap
        rowSpacing: root.vertical ? Tokens.barGroupGap : Tokens.gapMedium
    }
}
