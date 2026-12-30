import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Dots-hyprland Material 3 slider (CC-3, D-172 — dots QuickSlider/
// StyledSlider.Configuration.M):
//   - 30 px thick rounded track (radius 9): primary fill over secondary
//     container, 39 px handle 3 px wide (1.5 px while dragging)
//   - 20 px icon inside the track at the right end, moving onto the fill when
//     the value is >= 90 % (onPrimary) — clickable for mute when the caller
//     sets clickableIcon (CC-3 mute)
//   - percent tooltip above the handle while dragging
// Controlled component: `value` stays bound to the caller's model, a drag
// emits moved(next) and the caller updates the model.
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property string icon: ""
    property bool clickableIcon: false
    property real pending: value

    signal moved(real value)
    signal released()
    signal committed(real value)
    signal iconClicked()

    readonly property real span: to - from
    readonly property real shownValue: dragArea.pressed ? pending : value
    readonly property real ratio: {
        if (span <= 0)
            return 0
        return Math.max(0, Math.min(1, (shownValue - from) / span))
    }
    readonly property bool nearFull: ratio >= 0.9

    implicitHeight: Tokens.controlSliderHandleHeight
    implicitWidth: 180
    opacity: enabled ? 1 : 0.45

    onValueChanged: {
        if (!dragArea.pressed)
            pending = value
    }

    function setFromX(x) {
        const usable = Math.max(1, root.width)
        const r = Math.max(0, Math.min(1, x / usable))
        const next = root.from + r * root.span
        root.pending = next
        root.moved(next)
    }

    // Drag surface (first child so the track, handle and icon draw above it).
    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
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

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Tokens.controlSliderTrackWidth
        radius: Tokens.controlSliderTrackRadius
        color: Theme.c.colSecondaryContainer

        Rectangle {
            width: track.width * root.ratio
            height: parent.height
            radius: Tokens.controlSliderTrackRadius
            color: Theme.c.colPrimary
        }
    }

    Rectangle {
        id: handle
        x: Math.max(0, Math.min(root.width - width,
            root.ratio * root.width - width / 2))
        anchors.verticalCenter: parent.verticalCenter
        width: dragArea.pressed ? Tokens.controlSliderHandlePressedWidth
            : Tokens.controlSliderHandleWidth
        height: Tokens.controlSliderHandleHeight
        radius: Tokens.radiusFull
        color: Theme.c.colPrimary

        Behavior on width {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: iconArea
        x: root.nearFull
            ? Math.max(0, handle.x + handle.width
                - Tokens.controlSliderIconNearFullMargin - width)
            : root.width - width - Tokens.controlSliderIconMargin
        y: (root.height - height) / 2
        width: Tokens.controlSliderIconSize
        height: Tokens.controlSliderIconSize
        enabled: root.enabled && root.clickableIcon
        hoverEnabled: root.clickableIcon
        cursorShape: root.clickableIcon ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.iconClicked()

        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: Tokens.controlSliderIconSize
            color: root.nearFull ? Theme.c.colOnPrimary
                : Theme.c.colOnSecondaryContainer

            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }
    }

    Rectangle {
        id: tooltip
        z: 10
        visible: dragArea.pressed
        x: Math.max(0, Math.min(root.width - width,
            handle.x + handle.width / 2 - width / 2))
        y: -height - Tokens.gapTiny
        width: tooltipText.implicitWidth + Tokens.controlSliderTooltipPadX * 2
        height: tooltipText.implicitHeight + Tokens.controlSliderTooltipPadY * 2
        radius: Tokens.radiusVerySmall
        color: Theme.c.colTooltip

        Text {
            id: tooltipText
            anchors.centerIn: parent
            text: Math.round(root.ratio * 100) + "%"
            color: Theme.c.colOnTooltip
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
