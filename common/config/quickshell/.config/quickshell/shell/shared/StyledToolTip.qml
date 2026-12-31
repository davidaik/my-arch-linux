import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Hover tooltip — dots-hyprland StyledToolTip / StyledToolTipContent (D-193).
//
// Like dots, this is a QtQuick.Controls ToolTip (a popup rendered above the
// window content), so it is not clipped by ancestor `clip: true` containers or
// the layer window bounds (the left sidebar is only 460 px wide; an in-window
// tooltip Item was cut off near the panel borders — D-215 follow-up). Qt
// positions the popup next to its parent item automatically.
//
// Style: inverse-surface colTooltip fill, colOnTooltip smaller text, 10 x 5 px
// padding, radiusVerySmall (8 px) corners and wrap at tooltipMaxWidth with a
// grow-in animation.
//
// Declare it as a child of the hoverable control. Visibility follows `shown`;
// `extraVisibleCondition` opts into following the parent's
// `hovered`/`containsMouse` property and `alternativeVisibleCondition` matches
// the dots StyledToolTip API for right-click / forced tooltips.
// root.placement is kept for API compatibility (top/bottom/left/right); the
// popup lets Qt pick the side so it never clips at the edges.
ToolTip {
    id: root

    property bool shown: false
    property bool extraVisibleCondition: false
    property bool alternativeVisibleCondition: false
    property string placement: "top"

    readonly property bool parentHovered: !parent
        ? false
        : (parent.hovered !== undefined
            ? parent.hovered
            : (parent.containsMouse !== undefined ? parent.containsMouse : false))
    readonly property bool visibleCondition: text !== "" && (shown
        || alternativeVisibleCondition
        || (extraVisibleCondition && parentHovered))

    delay: 0
    padding: 0
    background: null
    visible: visibleCondition

    TextMetrics {
        id: metrics
        font: label.font
        text: root.text
    }

    readonly property real tooltipWidth: Math.min(metrics.boundingRect.width,
        Tokens.tooltipMaxWidth)

    contentItem: Rectangle {
        id: bubble
        color: Theme.c.colTooltip
        radius: Tokens.radiusVerySmall
        clip: true
        implicitWidth: root.tooltipWidth + Tokens.tooltipPadH * 2
        implicitHeight: label.implicitHeight + Tokens.tooltipPadV * 2

        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        Text {
            id: label
            anchors.centerIn: parent
            width: root.tooltipWidth
            text: root.text
            wrapMode: Text.Wrap
            color: Theme.c.colOnTooltip
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.tooltipFontSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
