import QtQuick
import "Tokens.js" as Tokens

// Shared horizontal slider (control center / menus, AUDIO-2, CC-3). Value is
// 0…1; emits moved(value) while dragging and released() at the end so callers
// can apply changes live without spamming the service.
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    // `enabled` is Item.enabled (default true) — not redeclared (D-144).
    property string icon: ""

    signal moved(real value)
    signal released()
    signal committed(real value)

    readonly property real ratio: {
        var span = to - from
        if (span <= 0)
            return 0
        return Math.max(0, Math.min(1, (value - from) / span))
    }

    implicitHeight: Tokens.touchTarget
    implicitWidth: 180
    opacity: enabled ? 1 : 0.45

    // Controlled component: `value` stays bound to the caller's model; a drag
    // emits moved(next) and the caller updates the model (which moves the
    // slider). The knob animates to the bound value (Phase 7).
    property real pending: value

    function setFromX(x) {
        var left = icon !== "" ? Tokens.iconSizeLarge + Tokens.gapMedium : 0
        var usable = Math.max(1, width - left)
        var r = Math.max(0, Math.min(1, (x - left) / usable))
        var next = from + r * (to - from)
        pending = next
        moved(next)
    }

    Icon {
        id: iconItem
        visible: root.icon !== ""
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: Tokens.iconSizeLarge
        color: Theme.c.colOnLayer1
    }

    Rectangle {
        id: track
        anchors.left: iconItem.visible ? iconItem.right : parent.left
        anchors.leftMargin: iconItem.visible ? Tokens.gapMedium : 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        radius: Tokens.radiusFull
        color: Theme.c.colSurfaceVariant

        Rectangle {
            width: Math.max(height, track.width * root.ratio)
            height: parent.height
            radius: Tokens.radiusFull
            color: root.enabled ? Theme.c.colPrimary : Theme.c.colOutline
            Behavior on width {
                enabled: !sliderMouse.pressed
                NumberAnimation { duration: Theme.motion(Tokens.durationFastSpatial); easing.type: Easing.OutCubic }
            }
        }

        Rectangle {
            x: Math.max(0, Math.min(track.width - width, track.width * root.ratio - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary
            border.width: 2
            border.color: Theme.c.colSurface
        }
    }

    MouseArea {
        id: sliderMouse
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
}
