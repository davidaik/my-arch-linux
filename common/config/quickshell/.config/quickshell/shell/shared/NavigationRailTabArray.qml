import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Animated navigation rail tabs — dots-hyprland NavigationRailTabArray
// (D-189, D-219). Hosts NavigationRailButtons in a ColumnLayout and slides a
// secondaryContainer pill to the active tab (bindings read the live child
// button like dots, so the pill width/height follow the delegates).
Item {
    id: root

    property int currentIndex: 0
    property bool expanded: false
    default property alias tabData: tabBarColumn.data

    implicitHeight: tabBarColumn.implicitHeight
    implicitWidth: tabBarColumn.implicitWidth
    Layout.topMargin: Tokens.settingsRailTabsTopMargin

    Rectangle {
        readonly property real itemHeight: tabBarColumn.children[0]
            && tabBarColumn.children[0].baseSize !== undefined
            ? tabBarColumn.children[0].baseSize : Tokens.settingsRailButtonSize
        readonly property real baseHighlightHeight: tabBarColumn.children[0]
            && tabBarColumn.children[0].baseHighlightHeight !== undefined
            ? tabBarColumn.children[0].baseHighlightHeight
            : Tokens.settingsRailHighlightHeight

        anchors {
            top: tabBarColumn.top
            left: tabBarColumn.left
            topMargin: itemHeight * root.currentIndex
                + (root.expanded ? 0 : ((itemHeight - baseHighlightHeight) / 2))
        }
        radius: Tokens.radiusFull
        color: Theme.c.colSecondaryContainer
        implicitHeight: root.expanded ? itemHeight : baseHighlightHeight
        implicitWidth: tabBarColumn.children[root.currentIndex]
            && tabBarColumn.children[root.currentIndex].visualWidth !== undefined
            ? tabBarColumn.children[root.currentIndex].visualWidth : 100

        Behavior on anchors.topMargin {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
    }

    ColumnLayout {
        id: tabBarColumn
        anchors.fill: parent
        spacing: 0
    }
}
