import QtQuick
import Quickshell
import "Tokens.js" as Tokens

// Layer-window popup tooltip — dots-hyprland PopupToolTip (D-219). Unlike the
// in-window StyledToolTip (Qt Controls ToolTip), this renders the bubble in a
// separate PopupWindow anchored to the parent item so it can extend past
// layer surfaces.
Item {
    id: root

    property string text: ""
    property bool extraVisibleCondition: true
    property bool alternativeVisibleCondition: false
    property real horizontalPadding: Tokens.tooltipPadH
    property real verticalPadding: Tokens.tooltipPadV
    property real horizontalMargin: horizontalPadding
    property real verticalMargin: verticalPadding

    readonly property bool internalVisibleCondition:
        (extraVisibleCondition
            && (parent.hovered === undefined || parent.hovered))
        || alternativeVisibleCondition

    property var anchorEdges: Edges.Top
    property var anchorGravity: anchorEdges

    Loader {
        anchors.fill: parent
        active: root.internalVisibleCondition
        sourceComponent: PopupWindow {
            visible: true
            anchor {
                window: root.QsWindow.window
                item: root.parent
                edges: root.anchorEdges
                gravity: root.anchorGravity
            }
            mask: Region { item: null }
            color: "transparent"
            implicitWidth: tooltipContent.implicitWidth + root.horizontalMargin * 2
            implicitHeight: tooltipContent.implicitHeight + root.verticalMargin * 2

            StyledToolTipContent {
                id: tooltipContent
                anchors.centerIn: parent
                text: root.text
                shown: root.internalVisibleCondition
                horizontalPadding: root.horizontalPadding
                verticalPadding: root.verticalPadding
            }
        }
    }
}
