import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 slider — dots-hyprland StyledSlider (D-175, D-219).
// Configuration = track width in px (Wavy 4, XS 12, S 18, M 30, L 42, XL 72);
// 3 px handle (1.5 px pressed), 4 px side margins, split primary fill /
// secondary-container track around the handle and divider values, 3 px stop
// dots, optional wavy fill and a drag tooltip. A Qt Quick Controls Slider, so
// `value`/`from`/`to`, `pressed` and `moved()` behave like the reference
// (our earlier controlled `Slider` primitive remains for existing callers).
Slider {
    id: root

    enum Configuration {
        Wavy = 4,
        XS = 12,
        S = 18,
        M = 30,
        L = 42,
        XL = 72
    }

    // End-of-track dot; follows `to`, since callers use ranges other than 0-1.
    property list<real> stopIndicatorValues: [to]
    property list<real> dividerValues: []
    property int configuration: StyledSlider.Configuration.S

    property real handleDefaultWidth: Tokens.sliderHandleDefaultWidth
    property real handlePressedWidth: Tokens.sliderHandlePressedWidth
    property color highlightColor: Theme.c.colPrimary
    property color trackColor: Theme.c.colSecondaryContainer
    property color handleColor: Theme.c.colPrimary
    property color dotColor: Theme.c.m3onSecondaryContainer
    property color dotColorHighlighted: Theme.c.m3onPrimary
    property real unsharpenRadius: Tokens.radiusUnsharpen
    property real trackWidth: configuration
    property real trackRadius: Tokens.sliderTrackRadius(configuration)
    property real handleHeight: Tokens.sliderHandleHeight(configuration)
    property real handleWidth: root.pressed ? handlePressedWidth : handleDefaultWidth
    property real handleMargins: Tokens.sliderHandleMargins
    property real dividerMargins: Tokens.sliderDividerMargins
    property real trackDotSize: Tokens.sliderDotSize
    property bool usePercentTooltip: true
    property string tooltipContent: usePercentTooltip
        ? Math.round(((value - from) / Math.max(1e-9, to - from)) * 100) + "%"
        : String(Math.round(value))
    property bool wavy: configuration === StyledSlider.Configuration.Wavy
    property bool animateWave: true
    property real waveAmplitudeMultiplier: wavy ? 0.5 : 0
    property real waveFrequency: 6
    property real waveFps: 60

    leftPadding: handleMargins
    rightPadding: handleMargins
    readonly property real effectiveDraggingWidth: Math.max(1,
        width - leftPadding - rightPadding)

    Layout.fillWidth: true
    from: 0
    to: 1
    hoverEnabled: true

    Behavior on value {
        SmoothedAnimation { velocity: 650 }
    }
    Behavior on handleMargins {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    component TrackDot: Rectangle {
        required property real value
        readonly property real normalizedValue:
            (value - root.from) / Math.max(1e-9, root.to - root.from)
        anchors.verticalCenter: parent.verticalCenter
        x: root.handleMargins + (normalizedValue * root.effectiveDraggingWidth)
            - (root.trackDotSize / 2)
        width: root.trackDotSize
        height: root.trackDotSize
        radius: Tokens.radiusFull
        color: normalizedValue > root.visualPosition
            ? root.dotColor : root.dotColorHighlighted

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onPressed: (mouse) => mouse.accepted = false
        cursorShape: root.pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    }

    background: Item {
        id: background
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.width
        implicitHeight: root.trackWidth

        readonly property var normalizedDividers: root.dividerValues.map(
            (v) => (v - root.from) / Math.max(1e-9, root.to - root.from))
        readonly property var filteredDividers: normalizedDividers.filter(
            (v) => Math.abs(v - root.visualPosition) * root.effectiveDraggingWidth
                > root.handleMargins + root.handleWidth / 2 - root.dividerMargins)
        readonly property var leftValues: [0,
            ...filteredDividers.filter((v) => v < root.visualPosition),
            root.visualPosition]
        readonly property var rightValues: [root.visualPosition,
            ...filteredDividers.filter((v) => v > root.visualPosition), 1]
        readonly property var leftWidths: leftValues.map(
            (v, i, a) => a[i + 1] - v).slice(0, -1)
        readonly property var rightWidths: rightValues.map(
            (v, i, a) => a[i + 1] - v).slice(0, -1)

        // Left of the handle: primary fill, split at divider values.
        Repeater {
            model: background.leftWidths.length

            Rectangle {
                required property int index
                readonly property real leftMargin: index > 0
                    ? root.dividerMargins : 0
                readonly property real rightMargin:
                    index < background.leftWidths.length - 1
                    ? root.dividerMargins : root.handleMargins
                anchors.verticalCenter: background.verticalCenter
                x: background.leftValues[index] * root.effectiveDraggingWidth
                    + leftMargin + (index > 0 ? root.leftPadding : 0)
                width: Math.max(0,
                    background.leftWidths[index] * root.effectiveDraggingWidth
                    - leftMargin - rightMargin
                    - (index === background.leftWidths.length - 1
                        ? root.handleWidth / 2 : 0)
                    + (index === 0 ? root.leftPadding : 0))
                height: root.trackWidth
                visible: !root.wavy
                color: root.highlightColor
                topLeftRadius: index === 0 ? root.trackRadius
                    : root.unsharpenRadius
                bottomLeftRadius: topLeftRadius
                topRightRadius: root.unsharpenRadius
                bottomRightRadius: root.unsharpenRadius
            }
        }

        // Left of the handle, wavy configuration.
        Repeater {
            model: background.leftWidths.length

            Loader {
                required property int index
                anchors.verticalCenter: background.verticalCenter
                property real leftMargin: index > 0 ? root.dividerMargins : 0
                property real rightMargin:
                    index < background.leftWidths.length - 1
                    ? root.dividerMargins : root.handleMargins
                x: background.leftValues[index] * root.effectiveDraggingWidth
                    + leftMargin + (index > 0 ? root.leftPadding : 0)
                width: Math.max(0,
                    background.leftWidths[index] * root.effectiveDraggingWidth
                    - leftMargin - rightMargin
                    - (index === background.leftWidths.length - 1
                        ? root.handleWidth / 2 : 0)
                    + (index === 0 ? root.leftPadding : 0))
                height: root.trackWidth
                active: root.wavy
                sourceComponent: WavyLine {
                    id: wavyFill
                    frequency: root.waveFrequency
                    fullLength: root.width
                    color: root.highlightColor
                    amplitudeMultiplier: root.wavy ? 0.5 : 0
                    lineWidth: root.trackWidth
                    Connections {
                        target: root
                        function onValueChanged() { wavyFill.requestPaint() }
                        function onHighlightColorChanged() { wavyFill.requestPaint() }
                    }
                    FrameAnimation {
                        running: root.animateWave
                        onTriggered: wavyFill.requestPaint()
                    }
                }
            }
        }

        // Right of the handle: unfilled secondary-container track.
        Repeater {
            model: background.rightWidths.length

            Rectangle {
                required property int index
                readonly property real rightMargin:
                    index < background.rightWidths.length - 1
                    ? root.dividerMargins : 0
                anchors.verticalCenter: background.verticalCenter
                x: background.rightValues[index] * root.effectiveDraggingWidth
                    + (index === 0 ? root.handleMargins : root.dividerMargins)
                    + (index === 0 ? root.handleWidth / 2 : 0) + root.leftPadding
                width: Math.max(0,
                    background.rightWidths[index] * root.effectiveDraggingWidth
                    - (index === 0 ? root.handleMargins : root.dividerMargins)
                    - rightMargin
                    - (index === 0 ? root.handleWidth / 2 : 0)
                    + (index === background.rightWidths.length - 1
                        ? root.rightPadding : 0))
                height: root.trackWidth
                color: root.trackColor
                topLeftRadius: root.unsharpenRadius
                bottomLeftRadius: root.unsharpenRadius
                topRightRadius: index === background.rightWidths.length - 1
                    ? root.trackRadius : root.unsharpenRadius
                bottomRightRadius: topRightRadius
            }
        }

        Repeater {
            model: root.stopIndicatorValues
            TrackDot {
                required property real modelData
                value: modelData
            }
        }
    }

    handle: Rectangle {
        id: handle
        implicitWidth: root.handleWidth
        implicitHeight: root.handleHeight
        x: root.leftPadding + (root.visualPosition * root.effectiveDraggingWidth)
            - (root.handleWidth / 2)
        anchors.verticalCenter: parent.verticalCenter
        radius: Tokens.radiusFull
        color: root.handleColor

        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        StyledToolTip {
            extraVisibleCondition: false
            alternativeVisibleCondition: root.pressed
            text: root.tooltipContent
            font.family: Tokens.fontNumbers
        }
    }
}
