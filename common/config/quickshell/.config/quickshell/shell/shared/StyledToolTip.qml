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
    // Dots StyledToolTip exposes `extraVisibleCondition` (follow parent
    // hover, default true there) and `alternativeVisibleCondition`. Ours keeps
    // the default false so existing `shown:` callers are unchanged while the
    // ported widgets can opt into the dots behaviour explicitly (D-219).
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

    // Dots StyledToolTipContent: the outer Item reserves the full content
    // size, while the bubble itself grows from 0 x 0 and fades in when `shown`
    // turns true (and back out when it turns false), animated with the dots
    // elementMoveFast NumberAnimation (200 ms, expressiveEffects bezier curve).
    contentItem: Item {
        id: content

        // The label's own unwrapped width, rounded up. Not TextMetrics: its
        // boundingRect is the drawn ink, often narrower than the line, which
        // wrapped short texts such as "51" (D-193 follow-up).
        readonly property real tooltipWidth: Math.min(
            Math.ceil(label.implicitWidth), Tokens.tooltipMaxWidth)

        implicitWidth: tooltipWidth + 2 * Tokens.tooltipPadH
        implicitHeight: label.implicitHeight + 2 * Tokens.tooltipPadV

        Rectangle {
            id: bubble
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }
            color: Theme.c.colTooltip
            radius: Tokens.radiusVerySmall
            clip: true
            opacity: root.visibleCondition ? 1 : 0
            implicitWidth: root.visibleCondition
                ? (content.tooltipWidth + 2 * Tokens.tooltipPadH) : 0
            implicitHeight: root.visibleCondition
                ? (label.implicitHeight + 2 * Tokens.tooltipPadV) : 0

            Behavior on implicitWidth {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
            Behavior on implicitHeight {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }

            Text {
                id: label
                anchors.centerIn: parent
                width: content.tooltipWidth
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
}
