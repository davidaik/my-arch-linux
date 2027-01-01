import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Control-center quick slider (CC-3, D-175, D-308): the shared Slider with a
// 40 px track and a 4 px handle.
//   - 22 px symbol at the start of the track; it moves past the handle when the
//     fill is too short to hold it. Clickable for mute when the caller sets
//     clickableIcon (CC-3 mute)
//   - optional secondary symbol (brightness `wb_twilight`) at 30 % of the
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
    property var stopIndicatorValues: [1]
    property real secondaryIconLocation: Tokens.controlSecondaryIconLocation
    readonly property var dividerValues: secondaryIcon !== ""
        ? [secondaryIconLocation] : []

    property real pending: value
    readonly property bool dragging: slider.dragging

    signal moved(real value)
    signal released()
    signal committed(real value)
    signal iconClicked()

    readonly property bool iconOnFill: slider.handleX - slider.handleMargins
        >= Tokens.controlSliderIconMargin + Tokens.controlSliderIconSize
            + Tokens.controlSliderInnerRadius
    readonly property bool secondaryNear: {
        const d = secondaryIconLocation - slider.visualPosition
        return d <= 0.1
            && d > (slider.handleWidth + Tokens.controlSliderSecondaryIconMargin
                - Tokens.controlSliderIconNearFullMargin)
                / slider.effectiveDraggingWidth
    }
    readonly property real secondaryRightEdge: secondaryNear
        ? slider.handleRight - Tokens.controlSliderIconNearFullMargin
        : width - ((1 - secondaryIconLocation) * slider.effectiveDraggingWidth
            + slider.handleMargins + Tokens.controlSliderSecondaryIconMargin)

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
        configuration: Tokens.sliderConfigExpressive
        innerRadius: Tokens.controlSliderInnerRadius
        handleHeight: Tokens.controlSliderHandleHeight
        handleDefaultWidth: Tokens.controlSliderHandleWidth
        handlePressedWidth: Tokens.controlSliderHandlePressedWidth
        handleMargins: Tokens.controlSliderHandleMargins
        stopIndicatorValues: root.stopIndicatorValues
        dividerValues: root.dividerValues
        tooltipOverride: root.tooltipOverride
        onMoved: (v) => root.moved(v)
        onReleased: root.released()
        onCommitted: (v) => root.committed(v)
    }

    Icon {
        id: mainIcon
        x: root.iconOnFill ? Tokens.controlSliderIconMargin
            : slider.handleRight + slider.handleMargins
                + Tokens.controlSliderInnerRadius
        y: (root.height - height) / 2
        visible: root.icon !== ""
        name: root.icon
        fill: 1
        size: Tokens.controlSliderIconSize
        color: root.iconOnFill ? Theme.c.colOnPrimary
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
        size: Tokens.controlSliderSecondaryIconSize
        color: slider.visualPosition >= root.secondaryIconLocation - 0.1
            ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer

        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }
}
