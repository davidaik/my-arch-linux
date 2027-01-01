import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens
import "DisplayLayout.js" as DisplayLayout

// Map of the displays in use (DISP-3, D-329). Drag one to where it stands: the
// outline shows the place it will take, next to another display.
Rectangle {
    id: root

    // [{ name, label, detail, x, y, w, h }] in Hyprland layout coordinates.
    property var displays: []

    signal arranged(var places)

    readonly property int pad: 16
    // Shown until Hyprland reports the new layout.
    property var pending: null
    readonly property var places: pending || displays
    property string dragged: ""
    // Layout the drop would give.
    property var preview: null
    // The boxes keep their scale and origin during a drag.
    property var view: ({ scale: 1, x: 0, y: 0 })
    // Stays the same while only positions change, so the boxes are kept.
    readonly property string names: displays.map(display => display.name).join("\n")

    function place(list, name) {
        return list.find(item => item.name === name) || ({ name: name, x: 0, y: 0, w: 0, h: 0 })
    }

    function fit() {
        if (dragged !== "" || places.length === 0 || width <= 0)
            return
        var left = Math.min(...places.map(p => p.x))
        var top = Math.min(...places.map(p => p.y))
        var w = Math.max(...places.map(p => p.x + p.w)) - left
        var h = Math.max(...places.map(p => p.y + p.h)) - top
        // Leaves room to put any display above or below another one.
        var tallest = Math.max(...places.map(p => p.h))
        var scale = Math.min((width - 2 * pad) / w, (height - 2 * pad) / Math.max(h, 2 * tallest))
        view = { scale: scale, x: (width - w * scale) / 2 - left * scale,
            y: (height - h * scale) / 2 - top * scale }
    }

    function drop() {
        var next = preview
        dragged = ""
        preview = null
        if (next && !DisplayLayout.samePlaces(next, places)) {
            pending = next
            pendingTimer.restart()
            arranged(next)
        }
        fit()
    }

    onDisplaysChanged: {
        pending = null
        // A display was plugged in or removed: the drag is about an old layout.
        if (dragged !== "" && preview && preview.length !== displays.length) {
            dragged = ""
            preview = null
        }
        fit()
    }
    onWidthChanged: fit()
    onHeightChanged: fit()

    implicitHeight: 240
    radius: Tokens.radiusSmall
    color: Theme.c.colSettingsField
    clip: true

    // Back to the real layout when the change was refused.
    Timer {
        id: pendingTimer
        interval: 4000
        onTriggered: {
            root.pending = null
            root.fit()
        }
    }

    Rectangle {
        readonly property var target: root.place(root.preview || [], root.dragged)

        visible: root.dragged !== "" && root.preview !== null
        x: root.view.x + target.x * root.view.scale + 1
        y: root.view.y + target.y * root.view.scale + 1
        width: target.w * root.view.scale - 2
        height: target.h * root.view.scale - 2
        radius: Tokens.radiusSmall
        color: "transparent"
        border.width: 2
        border.color: Theme.c.colPrimary
    }

    Repeater {
        model: root.names === "" ? [] : root.names.split("\n")

        delegate: Rectangle {
            id: box

            required property string modelData
            readonly property var info: root.place(root.displays, modelData)
            readonly property var spot: root.place(root.places, modelData)
            readonly property bool held: root.dragged === modelData
            readonly property color contentColor: held
                ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
            property real dragX: 0
            property real dragY: 0

            // 1 px on each side keeps neighbours apart.
            x: (held ? dragX : root.view.x + spot.x * root.view.scale) + 1
            y: (held ? dragY : root.view.y + spot.y * root.view.scale) + 1
            z: held ? 1 : 0
            width: Math.max(0, spot.w * root.view.scale - 2)
            height: Math.max(0, spot.h * root.view.scale - 2)
            radius: Tokens.radiusSmall
            color: held ? Theme.c.colPrimary : Theme.c.colSecondaryContainer
            opacity: held ? 0.85 : 1

            component Settle: NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedDecel
            }

            Behavior on x { enabled: !box.held; Settle {} }
            Behavior on y { enabled: !box.held; Settle {} }
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: box.contentColor
                opacity: mouse.containsMouse && !box.held ? Tokens.stateHoverOpacity : 0
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - 12

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: box.info.label || ""
                    color: box.contentColor
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightEmphasized
                }
                StyledText {
                    visible: box.height > 56
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: box.info.detail || ""
                    color: box.contentColor
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall - 2)
                }
            }

            MouseArea {
                id: mouse

                property point grab

                anchors.fill: parent
                hoverEnabled: true
                // The page must not scroll instead.
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                onPressed: (event) => grab = Qt.point(event.x + 1, event.y + 1)
                onPositionChanged: (event) => {
                    if (!pressed)
                        return
                    var at = mapToItem(root, event.x, event.y)
                    if (!box.held) {
                        // A click with a slight movement is not a drag.
                        if (Math.hypot(event.x + 1 - grab.x, event.y + 1 - grab.y) < 6)
                            return
                        root.dragged = box.modelData
                    }
                    box.dragX = DisplayLayout.clamp(at.x - grab.x, 0, root.width - box.width - 2)
                    box.dragY = DisplayLayout.clamp(at.y - grab.y, 0, root.height - box.height - 2)
                    root.preview = DisplayLayout.moved(root.places, box.modelData,
                        (box.dragX - root.view.x) / root.view.scale,
                        (box.dragY - root.view.y) / root.view.scale,
                        12 / root.view.scale)
                }
                onReleased: if (box.held) root.drop()
                onCanceled: {
                    if (box.held) {
                        root.dragged = ""
                        root.preview = null
                        root.fit()
                    }
                }
            }
        }
    }
}
