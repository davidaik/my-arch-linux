import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Navigation rail tab — dots-hyprland NavigationRailButton (D-189, D-193,
// D-219). Layout mirrors the dots widget: a fixed baseSize (56 px) icon area
// with the label underneath (collapsed) or beside it (expanded), so the label
// never moves with visualWidth; the pill background spans visualWidth.
TabButton {
    id: root

    property bool toggled: false
    property string buttonIcon: ""
    property real buttonIconRotation: 0
    property string buttonText: ""
    property bool expanded: false
    property bool showToggledHighlight: true
    readonly property real visualWidth: root.expanded
        ? root.baseSize + 20 + itemText.implicitWidth : root.baseSize

    property real baseSize: Tokens.settingsRailButtonSize
    property real baseHighlightHeight: Tokens.settingsRailHighlightHeight
    property real highlightCollapsedTopMargin: 8

    padding: 0
    hoverEnabled: true

    // The navigation item's target area spans the full rail width.
    Layout.fillWidth: true
    implicitHeight: baseSize

    background: null
    PointingHandInteraction {}

    contentItem: Item {
        id: buttonContent
        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: undefined
        }
        implicitWidth: root.visualWidth
        implicitHeight: root.expanded
            ? itemIconBackground.implicitHeight
            : itemIconBackground.implicitHeight + itemText.implicitHeight

        Rectangle {
            id: itemBackground
            anchors {
                top: itemIconBackground.top
                bottom: itemIconBackground.bottom
                left: itemIconBackground.left
            }
            // Dots: when expanded the highlight spans the full button height
            // (collapsed: the 32 px icon pill).
            states: State {
                name: "expanded"
                when: root.expanded
                AnchorChanges {
                    target: itemBackground
                    anchors.top: buttonContent.top
                    anchors.left: buttonContent.left
                    anchors.bottom: buttonContent.bottom
                }
                PropertyChanges {
                    target: itemBackground
                    implicitWidth: root.visualWidth
                }
            }
            transitions: Transition {
                AnchorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                }
                PropertyAnimation {
                    target: itemBackground
                    property: "implicitWidth"
                    duration: Theme.motion(Tokens.durationDefaultSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                }
            }
            implicitWidth: root.visualWidth
            radius: Tokens.radiusFull
            color: root.toggled
                ? (root.showToggledHighlight
                    ? (root.down ? Theme.c.colSecondaryContainerActive
                        : root.hovered ? Theme.c.colSecondaryContainerHover
                        : Theme.c.colSecondaryContainer)
                    : Tokens.withAlpha(Theme.c.colSecondaryContainer, 0))
                : (root.down ? Theme.c.colLayer1Active
                    : root.hovered ? Theme.c.colLayer1Hover : "transparent")

            Behavior on color {
                ColorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
        }

        Item {
            id: itemIconBackground
            // Always baseSize wide (dots): the label sits at its right edge
            // when expanded and stays centred under it when collapsed.
            implicitWidth: root.baseSize
            implicitHeight: root.baseHighlightHeight
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }

            MaterialSymbol {
                id: navRailButtonIcon
                rotation: root.buttonIconRotation
                anchors.centerIn: parent
                iconSize: Tokens.settingsRailIconSize
                fill: root.toggled ? 1 : 0
                font.weight: (root.toggled || root.hovered)
                    ? Font.DemiBold : Font.Normal
                text: root.buttonIcon
                color: root.toggled ? Theme.c.m3onSecondaryContainer
                    : Theme.c.colOnLayer1

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveEffects
                    }
                }
            }
        }

        StyledText {
            id: itemText
            anchors {
                top: itemIconBackground.bottom
                topMargin: 2
                horizontalCenter: itemIconBackground.horizontalCenter
            }
            states: State {
                name: "expanded"
                when: root.expanded
                AnchorChanges {
                    target: itemText
                    anchors {
                        top: undefined
                        horizontalCenter: undefined
                        left: itemIconBackground.right
                        verticalCenter: itemIconBackground.verticalCenter
                    }
                }
            }
            transitions: Transition {
                AnchorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                }
            }
            text: root.buttonText
            font.pixelSize: Theme.fs(Tokens.settingsRailLabelSize)
            color: Theme.c.colOnLayer1
        }
    }
}
