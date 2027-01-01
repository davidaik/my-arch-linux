import QtQuick
import "Tokens.js" as Tokens

// Shared Material 3 slider — a controlled port of dots-hyprland StyledSlider
// (D-175; CC-3, AUDIO-2/4, DISP-4, SETTINGS-2). Value stays bound to the
// caller's model; a drag emits moved(next) and the caller updates the model.
// Geometry follows dots StyledSlider:
//   - configuration = track width (XS 12, S 18, M 30, L 42, XL 72)
//   - 3 px handle (1.5 px while pressed) with dots' expressive width animation
//   - fill (primary) and track (secondary container) are split around the
//     handle and any dividerValues, with 2 px inner corners (unsharpen)
//   - stopIndicatorValues draw 3 px dots (onSecondaryContainer on the track,
//     onPrimary once filled)
//   - a percent/current-value tooltip follows the handle while dragging
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property int configuration: Tokens.sliderConfigS
    property var stopIndicatorValues: [1]
    property var dividerValues: []
    property bool usePercentTooltip: true
    // Optional explicit tooltip text (dots QuickSlider passes brightness /
    // gamma state here); empty falls back to the percent/value readout.
    property string tooltipOverride: ""

    // `enabled` is Item.enabled (default true) — not redeclared (D-144).
    property real pending: value
    readonly property bool dragging: dragArea.pressed
    property real displayValue: dragging ? pending : value

    signal moved(real value)
    signal released()
    signal committed(real value)

    readonly property real span: to - from
    readonly property real ratio: {
        if (span <= 0)
            return 0
        return Math.max(0, Math.min(1, (displayValue - from) / span))
    }
    readonly property real visualPosition: ratio
    readonly property string tooltipContent: tooltipOverride !== ""
        ? tooltipOverride
        : (usePercentTooltip
            ? Math.round(ratio * 100) + "%"
            : String(Math.round(displayValue)))

    readonly property real trackWidth: configuration
    property real innerRadius: Tokens.radiusUnsharpen
    property real handleDefaultWidth: Tokens.sliderHandleDefaultWidth
    property real handlePressedWidth: Tokens.sliderHandlePressedWidth
    readonly property real trackRadius: Tokens.sliderTrackRadius(configuration)
    property real handleHeight: Tokens.sliderHandleHeight(configuration)
    readonly property real handleWidth: dragging
        ? handlePressedWidth : handleDefaultWidth
    // Metrics below default to the dots values; the control center overrides
    // them (D-308).
    property real handleMargins: Tokens.sliderHandleMargins
    readonly property real dividerMargins: Tokens.sliderDividerMargins
    readonly property real effectiveDraggingWidth: Math.max(1, width - handleMargins * 2)
    readonly property real handleX: handleMargins
        + visualPosition * effectiveDraggingWidth - handleWidth / 2
    readonly property real handleRight: handleX + handleWidth
    readonly property real dotSize: Tokens.sliderDotSize

    readonly property color highlightColor: Theme.c.colPrimary
    readonly property color trackColor: Theme.c.colSecondaryContainer
    readonly property color handleColor: Theme.c.colPrimary
    readonly property color dotColor: Theme.c.colOnSecondaryContainer
    readonly property color dotColorHighlighted: Theme.c.colOnPrimary

    readonly property var normalizedDividers: {
        var out = []
        for (var i = 0; i < dividerValues.length; i++) {
            if (span > 0)
                out.push((dividerValues[i] - from) / span)
        }
        return out
    }
    readonly property var filteredDividers: {
        var out = []
        for (var i = 0; i < normalizedDividers.length; i++) {
            var v = normalizedDividers[i]
            if (Math.abs(v - visualPosition) * effectiveDraggingWidth
                > handleMargins + handleWidth / 2 - dividerMargins)
                out.push(v)
        }
        return out
    }
    readonly property var leftValues: {
        var out = [0]
        for (var i = 0; i < filteredDividers.length; i++) {
            if (filteredDividers[i] < visualPosition)
                out.push(filteredDividers[i])
        }
        out.push(visualPosition)
        return out
    }
    readonly property var leftWidths: {
        var out = []
        for (var i = 0; i < leftValues.length - 1; i++)
            out.push(leftValues[i + 1] - leftValues[i])
        return out
    }
    readonly property var rightValues: {
        var out = [visualPosition]
        for (var i = 0; i < filteredDividers.length; i++) {
            if (filteredDividers[i] > visualPosition)
                out.push(filteredDividers[i])
        }
        out.push(1)
        return out
    }
    readonly property var rightWidths: {
        var out = []
        for (var i = 0; i < rightValues.length - 1; i++)
            out.push(rightValues[i + 1] - rightValues[i])
        return out
    }

    implicitHeight: handleHeight
    implicitWidth: 180
    opacity: enabled ? 1 : 0.45

    onValueChanged: {
        if (!dragging)
            pending = value
    }

    Behavior on displayValue {
        SmoothedAnimation { velocity: 650 }
    }

    function setFromX(x) {
        var r = Math.max(0, Math.min(1,
            (x - handleMargins) / effectiveDraggingWidth))
        var next = from + r * span
        pending = next
        moved(next)
    }

    // Drag surface (first child so track, handle, dots and tooltip draw above).
    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: (mouse) => {
            root.pending = root.value
            root.setFromX(mouse.x)
        }
        onPositionChanged: (mouse) => {
            if (pressed)
                root.setFromX(mouse.x)
        }
        onReleased: {
            root.committed(root.pending)
            root.released()
        }
    }

    Item {
        id: background
        anchors.verticalCenter: parent.verticalCenter
        width: root.width
        height: root.trackWidth

        // Left of the handle: the primary fill, split at dividers.
        Repeater {
            model: root.leftWidths.length

            Rectangle {
                required property int index
                readonly property real leftMargin: index > 0 ? root.dividerMargins : 0
                readonly property real rightMargin: index < root.leftWidths.length - 1
                    ? root.dividerMargins : root.handleMargins
                x: root.leftValues[index] * root.effectiveDraggingWidth
                    + leftMargin + (index > 0 ? root.handleMargins : 0)
                width: Math.max(0,
                    root.leftWidths[index] * root.effectiveDraggingWidth
                    - leftMargin - rightMargin
                    - (index === root.leftWidths.length - 1
                        ? root.handleWidth / 2 : 0)
                    + (index === 0 ? root.handleMargins : 0))
                height: root.trackWidth
                color: root.highlightColor
                topLeftRadius: index === 0 ? root.trackRadius
                    : root.innerRadius
                bottomLeftRadius: topLeftRadius
                topRightRadius: root.innerRadius
                bottomRightRadius: root.innerRadius
            }
        }

        // Right of the handle: the unfilled track, split at dividers.
        Repeater {
            model: root.rightWidths.length

            Rectangle {
                required property int index
                readonly property real leftMargin: index > 0 ? root.dividerMargins
                    : root.handleMargins
                readonly property real rightMargin: index < root.rightWidths.length - 1
                    ? root.dividerMargins : 0
                x: root.rightValues[index] * root.effectiveDraggingWidth
                    + leftMargin + (index === 0 ? root.handleWidth / 2 : 0)
                    + root.handleMargins
                width: Math.max(0,
                    root.rightWidths[index] * root.effectiveDraggingWidth
                    - leftMargin - rightMargin
                    - (index === 0 ? root.handleWidth / 2 : 0)
                    + (index === root.rightWidths.length - 1
                        ? root.handleMargins : 0))
                height: root.trackWidth
                color: root.trackColor
                topLeftRadius: root.innerRadius
                bottomLeftRadius: root.innerRadius
                topRightRadius: index === root.rightWidths.length - 1
                    ? root.trackRadius : root.innerRadius
                bottomRightRadius: topRightRadius
            }
        }

        // Stop indicators (dots TrackDot): 3 px dots on the track / fill.
        Repeater {
            model: root.stopIndicatorValues

            Rectangle {
                required property real modelData
                readonly property real normalized: root.span > 0
                    ? (modelData - root.from) / root.span : 0
                x: root.handleMargins
                    + normalized * root.effectiveDraggingWidth - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: root.dotSize
                height: root.dotSize
                radius: Tokens.radiusFull
                color: normalized > root.visualPosition
                    ? root.dotColor : root.dotColorHighlighted

                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }
            }
        }
    }

    Rectangle {
        id: handle
        x: root.handleX
        anchors.verticalCenter: parent.verticalCenter
        width: root.handleWidth
        height: root.handleHeight
        radius: Tokens.radiusFull
        color: root.handleColor

        Behavior on width {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.OutCubic
            }
        }
    }

    // Dots StyledToolTipContent: tooltip rectangle above the handle, visible
    // while dragging, with the tooltip colour and 10 × 5 px padding.
    Rectangle {
        id: tooltip
        z: 10
        visible: root.dragging
        x: Math.max(0, Math.min(root.width - width,
            root.handleX + root.handleWidth / 2 - width / 2))
        y: -height - Tokens.gapTiny
        width: tooltipText.implicitWidth + Tokens.sliderTooltipPadX * 2
        height: tooltipText.implicitHeight + Tokens.sliderTooltipPadY * 2
        radius: Tokens.radiusVerySmall
        color: Theme.c.colTooltip

        Text {
            id: tooltipText
            anchors.centerIn: parent
            text: root.tooltipContent
            color: Theme.c.colOnTooltip
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
