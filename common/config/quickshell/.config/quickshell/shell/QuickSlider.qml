import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Dots-hyprland QuickSlider (CC-3, D-172, D-175 — dots QuickSliders'
// component QuickSlider: StyledSlider.Configuration.M):
//   - the shared dots StyledSlider in configuration M (30 px track radius 9,
//     39 px handle 3 px / 1.5 pressed, percent tooltip while dragging)
//   - 20 px Material symbol inside the track near the right end (onPrimary on
//     the fill once the value is >= 90 %); clickable for mute when the caller
//     sets clickableIcon (CC-3 mute)
//   - optional secondary symbol (dots brightness `wb_twilight`) at 30 % of the
//     track with a divider gap — the gamma side of the brightness slider
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property string icon: ""
    property string secondaryIcon: ""
    property bool clickableIcon: false
    property string tooltipOverride: ""
    property var stopIndicatorValues: []
    property real secondaryIconLocation: Tokens.controlSecondaryIconLocation
    readonly property var dividerValues: secondaryIcon !== ""
        ? [secondaryIconLocation] : []

    property real pending: value
    readonly property bool dragging: slider.dragging

    signal moved(real value)
    signal released()
    signal committed(real value)
    signal iconClicked()

    readonly property real iconSize: Tokens.controlSliderIconSize
    readonly property bool nearFull: slider.visualPosition >= 0.9
    readonly property real iconRightEdge: nearFull
        ? slider.handleRight - Tokens.controlSliderIconNearFullMargin
        : width - Tokens.controlSliderIconMargin
    readonly property bool secondaryNear: {
        const d = secondaryIconLocation - slider.visualPosition
        return d <= 0.1
            && d > (slider.handleWidth + Tokens.controlSliderIconMargin
                - Tokens.controlSliderIconNearFullMargin)
                / slider.effectiveDraggingWidth
    }
    readonly property real secondaryRightEdge: secondaryNear
        ? slider.handleRight - Tokens.controlSliderIconNearFullMargin
        : width - ((1 - secondaryIconLocation) * slider.effectiveDraggingWidth
            + slider.handleMargins + Tokens.controlSliderIconMargin)

    implicitHeight: slider.implicitHeight
    implicitWidth: 180
    opacity: enabled ? 1 : 0.45

    onValueChanged: {
        if (!slider.dragging)
            pending = value
    }

    Slider {
        id: slider
        anchors.fill: parent
        opacity: 1
        enabled: root.enabled
        value: root.value
        from: root.from
        to: root.to
        configuration: Tokens.sliderConfigM
        stopIndicatorValues: root.stopIndicatorValues
        dividerValues: root.dividerValues
        tooltipOverride: root.tooltipOverride
        onMoved: (v) => root.moved(v)
        onReleased: root.released()
        onCommitted: (v) => root.committed(v)
    }

    Icon {
        id: mainIcon
        x: root.iconRightEdge - width
        y: (root.height - height) / 2
        visible: root.icon !== ""
        name: root.icon
        size: root.iconSize
        color: root.nearFull ? Theme.c.colOnPrimary
            : Theme.c.colOnSecondaryContainer

        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }

    MouseArea {
        id: iconMouse
        visible: root.icon !== "" && root.clickableIcon
        enabled: root.enabled && root.clickableIcon
        x: mainIcon.x - 7
        y: mainIcon.y - 7
        width: mainIcon.width + 14
        height: mainIcon.height + 14
        hoverEnabled: root.clickableIcon
        cursorShape: Qt.PointingHandCursor
        onClicked: root.iconClicked()
    }

    Icon {
        id: secondaryIconItem
        x: root.secondaryRightEdge - width
        y: (root.height - height) / 2
        visible: root.secondaryIcon !== ""
        name: root.secondaryIcon
        size: root.iconSize
        color: slider.visualPosition >= root.secondaryIconLocation - 0.1
            ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer

        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }
}
