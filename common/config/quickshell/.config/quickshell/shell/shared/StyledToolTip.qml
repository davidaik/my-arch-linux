import QtQuick
import "Tokens.js" as Tokens

// Hover tooltip — dots-hyprland StyledToolTip / StyledToolTipContent (D-193)
// rendered in the overlay window (a QtQuick.Controls ToolTip popup cannot be
// hosted by a Wayland layer-shell surface, so the bubble is an Item instead).
// Style: inverse-surface colTooltip fill, colOnTooltip smaller text, 10 x 5 px
// padding, radiusVerySmall (8 px) corners and a grow-in animation.
//
// Declare it as a child of the hoverable control (the tooltip anchors itself
// to its parent's bounds and does not take pointer input). Visibility follows
// `shown`; `extraVisibleCondition` opts into following the parent's
// `hovered`/`containsMouse` property and `alternativeVisibleCondition` matches
// the dots StyledToolTip API for right-click / forced tooltips.
Item {
    id: root

    property string text: ""
    property bool shown: false
    property bool extraVisibleCondition: false
    property bool alternativeVisibleCondition: false
    // top | bottom | left | right — where the bubble sits relative to parent
    property string placement: "top"

    readonly property bool parentHovered: !parent
        ? false
        : (parent.hovered !== undefined
            ? parent.hovered
            : (parent.containsMouse !== undefined ? parent.containsMouse : false))
    readonly property bool visibleCondition: text !== "" && (shown
        || alternativeVisibleCondition
        || (extraVisibleCondition && parentHovered))

    visible: visibleCondition
    z: 1000

    width: bubble.width
    height: bubble.height

    x: {
        if (!parent)
            return 0
        if (placement === "right")
            return parent.width + Tokens.tooltipGap
        if (placement === "left")
            return -width - Tokens.tooltipGap
        return (parent.width - width) / 2
    }
    y: {
        if (!parent)
            return 0
        if (placement === "bottom")
            return parent.height + Tokens.tooltipGap
        if (placement === "left" || placement === "right")
            return (parent.height - height) / 2
        return -height - Tokens.tooltipGap
    }

    TextMetrics {
        id: metrics
        font: label.font
        text: root.text
    }

    readonly property real contentWidth: Math.min(metrics.boundingRect.width,
        Tokens.tooltipMaxWidth)

    Rectangle {
        id: bubble
        color: Theme.c.colTooltip
        radius: Tokens.radiusVerySmall
        clip: true
        width: root.visibleCondition
            ? root.contentWidth + Tokens.tooltipPadH * 2 : 0
        height: root.visibleCondition
            ? label.implicitHeight + Tokens.tooltipPadV * 2 : 0

        Behavior on width {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        Text {
            id: label
            anchors.centerIn: parent
            width: root.contentWidth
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
