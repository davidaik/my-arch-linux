import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Workspace indicator for one monitor (BAR-3, SHELL-3, SHELL-4, D-170 —
// dots-hyprland Workspaces): ten 26 px slots. The active workspace gets a 22 px
// primary pill, contiguous occupied workspaces share a merged 26 px-high
// secondary-container pill, each occupied slot shows the 18 px (monochrome) app
// icon of its biggest window, empty slots a 4.7 px dot. Left click switches to
// the hovered slot, right click toggles the overview, the wheel cycles
// workspaces. Slots are this monitor's own workspaces, and clicks and the wheel
// act on this monitor (D-330). Animations follow dots-hyprland (D-332): the
// active pill and the hover highlight stretch towards their target, occupied
// pills grow and merge, dots, numbers and icons cross-fade.
Item {
    id: root

    property var monitor
    property var screen
    // Vertical mode for the left/right bar (D-195): ten 26 px slots stacked in
    // a column.
    property bool vertical: false

    // Workspace indicator options (SETTINGS-2, D-197 — dots
    // bar.workspaces): count, app icons/numbers, tint and Super-hold numbers.
    readonly property int shown: ShellSettings.workspaceShown
    readonly property real cellWidth: Tokens.barWorkspaceWidth
    property bool superPressAndHeld: false
    readonly property int activeWsId: {
        var ws = root.monitor ? root.monitor.activeWorkspace : null
        return ws ? Number(ws.id) : ShellState.workspaceBase(root.monitor) + 1
    }
    readonly property int activeIndex: {
        var id = root.activeWsId - ShellState.workspaceBase(root.monitor)
        return (id >= 1 && id <= root.shown) ? id - 1 : -1
    }
    // Last slot the active pill was on: it stays there, hidden, while the active
    // workspace is outside the slots shown.
    property int pillIndex: 0
    onActiveIndexChanged: {
        if (activeIndex >= 0)
            pillIndex = activeIndex
    }
    Component.onCompleted: pillIndex = Math.max(0, activeIndex)
    readonly property var occupiedSlots: {
        var slots = []
        for (var i = 0; i < root.shown; i++)
            slots.push(root.isOccupied(i + 1))
        return slots
    }

    implicitWidth: vertical ? Tokens.barHeight : strip.width
    implicitHeight: vertical ? strip.height : Tokens.barHeight

    // The functions below take a slot number (1…shown).
    function workspaceFor(slot) {
        var id = ShellState.workspaceBase(root.monitor) + Number(slot)
        var list = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (var i = 0; i < list.length; i++) {
            var w = list[i]
            if (Number(w.id) === id && root.monitor
                && w.monitor && Number(w.monitor.id) === Number(root.monitor.id))
                return w
        }
        return null
    }

    function toplevelsFor(id) {
        var w = root.workspaceFor(id)
        return w && w.toplevels ? w.toplevels.values : []
    }

    function isOccupied(id) {
        return root.toplevelsFor(id).length > 0
    }

    // Largest window on the workspace by area, from the Hyprland clients IPC
    // object Quickshell keeps on each toplevel (dots-hyprland
    // HyprlandData.biggestWindowForWorkspace, D-179). Falls back to the
    // activated / first window when no size is reported.
    function biggestWindow(id) {
        var list = root.toplevelsFor(id)
        var best = null
        var bestArea = -1
        for (var i = 0; i < list.length; i++) {
            var win = list[i]
            if (!win)
                continue
            var ipc = win.lastIpcObject ? win.lastIpcObject : null
            var size = ipc && ipc.size ? ipc.size : null
            var area = size && size.length >= 2
                ? Number(size[0]) * Number(size[1]) : 0
            if (area > bestArea) {
                bestArea = area
                best = win
            }
        }
        return best
    }

    function windowAppId(win) {
        if (!win)
            return ""
        var id = win.wayland ? String(win.wayland.appId || "") : ""
        if (id === "")
            id = String(win.appId || "")
        return id
    }

    // Window class for icon lookup: Hyprland's clients `class` (what
    // dots-hyprland uses), then the Wayland app id.
    function windowClass(win) {
        if (!win)
            return ""
        var ipc = win.lastIpcObject ? win.lastIpcObject : null
        var cls = ipc && ipc.class ? String(ipc.class) : ""
        if (cls === "")
            cls = root.windowAppId(win)
        return cls
    }

    // Resolve the class through the desktop-entry / icon-theme guesses
    // (shared AppIcons, BAR-3, D-179) instead of using it as an icon name.
    function appIconFor(id) {
        var cls = root.windowClass(root.biggestWindow(id))
        if (cls === "")
            return ""
        return String(Quickshell.iconPath(AppIcons.guessIcon(cls), "") || "")
    }

    function iconColorFor(id) {
        // dots: colorize with colOnSecondaryContainer in dark mode, colOnPrimary
        // in light mode (Workspaces.qml).
        return Theme.isDark ? Theme.c.colOnSecondaryContainer : Theme.c.colOnPrimary
    }

    function numberLabel(id) {
        return String(id)
    }

    Timer {
        id: superNumberTimer
        interval: ShellSettings.workspaceShowNumberDelay
        repeat: false
        onTriggered: root.superPressAndHeld = true
    }

    Connections {
        target: ShellState
        function onSuperDownChanged() {
            if (ShellState.superDown) {
                superNumberTimer.restart()
            } else {
                superNumberTimer.stop()
                root.superPressAndHeld = false
            }
        }
    }

    function switchToHovered() {
        ShellState.focusMonitorWorkspace(root.monitor,
            Math.max(0, Math.min(root.shown - 1, workspaceMouse.hoverIndex)) + 1)
    }

    Item {
        id: strip
        anchors.centerIn: parent
        width: root.vertical ? Tokens.barHeight : root.shown * root.cellWidth
        height: root.vertical ? root.shown * root.cellWidth : Tokens.barHeight

        // Occupied workspaces: one pill per slot that stretches half a slot
        // under each occupied neighbour, so runs look merged and every change
        // animates (D-332). Drawn opaque into one layer, which then gets the
        // alpha of the muted colour: overlaps do not show.
        Item {
            id: occupiedLayer
            readonly property color pillColor: Theme.c.colSecondaryContainerMuted
            anchors.fill: parent
            layer.enabled: true
            opacity: pillColor.a

            Repeater {
                model: root.shown

                delegate: Rectangle {
                    id: occupiedPill
                    required property int index
                    readonly property bool occupied: root.occupiedSlots[index] === true
                    readonly property bool before: root.occupiedSlots[index - 1] === true
                    readonly property bool after: root.occupiedSlots[index + 1] === true
                    property real thickness: occupied ? root.cellWidth : 0
                    property real length: occupied
                        ? root.cellWidth * (1 + (before ? 0.5 : 0) + (after ? 0.5 : 0)) : 0
                    property real offset: root.cellWidth
                        * (!occupied ? 0.5 : before ? -0.5 : 0)
                    // The spatial curve overshoots: never below zero.
                    readonly property real across: Math.max(0, thickness)
                    readonly property real along: Math.max(0, length)

                    width: root.vertical ? across : along
                    height: root.vertical ? along : across
                    x: root.vertical ? (parent.width - width) / 2
                        : index * root.cellWidth + offset
                    y: root.vertical ? index * root.cellWidth + offset
                        : (parent.height - height) / 2
                    radius: Math.min(width, height) / 2
                    color: Qt.rgba(occupiedLayer.pillColor.r,
                        occupiedLayer.pillColor.g, occupiedLayer.pillColor.b, 1)

                    Behavior on thickness { SpatialAnimation {} }
                    Behavior on length { SpatialAnimation {} }
                    Behavior on offset { SpatialAnimation {} }
                }
            }
        }

        // Active workspace: 22 px primary pill.
        TrailingPill {
            id: activePill
            visible: root.activeIndex >= 0
            vertical: root.vertical
            index: root.pillIndex
            color: Theme.c.colPrimary
        }

        // Hover highlight: glides from the active pill to the hovered slot and
        // back; the same colour as the pill, so it is invisible at rest.
        TrailingPill {
            id: hoverPill
            readonly property real hoverFactor: workspaceMouse.containsMouse
                ? 1 - Tokens.stateHoverOpacity : 1
            readonly property real pressFactor: workspaceMouse.pressed
                ? 1 - Tokens.statePressOpacity : 1
            visible: workspaceMouse.containsMouse || root.activeIndex >= 0
            vertical: root.vertical
            index: workspaceMouse.containsMouse ? workspaceMouse.hoverIndex : root.pillIndex
            color: Theme.c.colPrimary
            // dots stacks the drag, hover and press state layers.
            opacity: 1 - (1 - Tokens.stateDragOpacity) * hoverFactor * pressFactor

            Behavior on opacity { FadeAnimation {} }
        }

        // Workspace number or dot (D-197), cross-fading.
        Item {
            id: labels
            anchors.fill: parent
            layer.enabled: true // mask of the on-primary sweep below

            Repeater {
                model: root.shown

                delegate: Item {
                    id: slot
                    required property int index
                    readonly property int wsId: index + 1
                    readonly property bool showingNumbers: root.superPressAndHeld
                        || (ShellSettings.workspaceAlwaysShowNumbers
                            && (!ShellSettings.workspaceShowAppIcons
                                || root.appIconFor(wsId) === ""))
                    // An app icon replaces the dot.
                    readonly property bool showingDot: !showingNumbers
                        && (!ShellSettings.workspaceShowAppIcons
                            || root.appIconFor(wsId) === "")
                    readonly property color contentColor: root.occupiedSlots[index] === true
                        ? Theme.c.colOnSecondaryContainer
                        : Theme.c.colOnLayer1Inactive

                    x: root.vertical ? 0 : index * root.cellWidth
                    y: root.vertical ? index * root.cellWidth : 0
                    width: root.vertical ? labels.width : root.cellWidth
                    height: root.vertical ? root.cellWidth : labels.height

                    StyledText {
                        anchors.centerIn: parent
                        opacity: slot.showingNumbers ? 1 : 0
                        visible: opacity > 0
                        text: root.numberLabel(slot.wsId)
                        color: slot.contentColor
                        font.pixelSize: Theme.fs(Tokens.barWorkspaceNumberSize
                            - ((text.length - 1) * (text !== "10")
                                * Tokens.barWorkspaceNumberShrink))

                        Behavior on opacity { FadeAnimation {} }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        opacity: slot.showingDot ? 1 : 0
                        visible: opacity > 0
                        width: Tokens.barWorkspaceDotSize
                        height: Tokens.barWorkspaceDotSize
                        radius: Tokens.radiusFull
                        color: slot.contentColor

                        Behavior on opacity { FadeAnimation {} }
                    }
                }
            }
        }

        // Dots and numbers turn on-primary exactly where the active pill covers
        // them: the pill again in that colour, masked by the labels.
        Item {
            id: sweepSource
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Rectangle {
                x: activePill.x
                y: activePill.y
                width: activePill.width
                height: activePill.height
                radius: activePill.radius
                color: Theme.c.colOnPrimary
            }
        }

        MultiEffect {
            anchors.fill: parent
            visible: activePill.visible
            source: sweepSource
            maskEnabled: true
            maskSource: labels
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        // App icon of the biggest window (18 px, colorized). Holding Super
        // shrinks it into the corner, next to the number.
        Repeater {
            model: root.shown

            delegate: Item {
                id: iconSlot
                required property int index
                readonly property string iconPath: root.appIconFor(index + 1)
                // Kept while the icon fades out after its window closed.
                property string lastIconPath: ""
                readonly property bool present: ShellSettings.workspaceShowAppIcons
                    && iconPath !== ""
                property real cornerMargin: present && !root.superPressAndHeld
                    ? Tokens.barWorkspaceIconCornerMargin
                    : Tokens.barWorkspaceIconShrunkMargin

                function keepIcon() {
                    if (iconPath !== "")
                        lastIconPath = iconPath
                }
                onIconPathChanged: keepIcon()
                Component.onCompleted: keepIcon()

                Behavior on cornerMargin { SpatialAnimation {} }

                // The 26 px square in the middle of the bar.
                x: root.vertical ? (strip.width - width) / 2 : index * root.cellWidth
                y: root.vertical ? index * root.cellWidth : (strip.height - height) / 2
                width: root.cellWidth
                height: root.cellWidth

                Item {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: iconSlot.cornerMargin
                    anchors.bottomMargin: iconSlot.cornerMargin
                    width: Tokens.barWorkspaceIconSize
                    height: Tokens.barWorkspaceIconSize
                    opacity: iconSlot.present ? 1 : 0
                    visible: opacity > 0
                    scale: root.superPressAndHeld ? Tokens.barWorkspaceIconShrunkScale : 1

                    Behavior on opacity { FadeAnimation {} }
                    Behavior on scale { SpatialAnimation {} }

                    Image {
                        id: appImage
                        anchors.fill: parent
                        source: iconSlot.lastIconPath
                        sourceSize.width: Tokens.barWorkspaceIconSize * 2
                        sourceSize.height: Tokens.barWorkspaceIconSize * 2
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }

                    Rectangle {
                        id: circleMask
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.c.colOnLayer0
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: appImage
                        source: appImage
                        colorization: ShellSettings.workspaceMonochromeIcons
                            ? Tokens.barWorkspaceIconColorization
                            : Tokens.barWorkspaceIconColorizationSoft
                        colorizationColor: root.iconColorFor(iconSlot.index + 1)
                        brightness: 0
                        maskEnabled: true
                        maskSource: circleMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                }
            }
        }
    }

    MouseArea {
        id: workspaceMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        readonly property int hoverIndex: containsMouse
            ? Math.max(0, Math.min(root.shown - 1,
                Math.floor((root.vertical ? mouseY : mouseX) / root.cellWidth)))
            : -1

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                ShellState.toggleOverlay("overview")
                return
            }
            root.switchToHovered()
        }

        onWheel: (wheel) => {
            var slot = ShellState.workspaceSlot(root.activeWsId)
                + (wheel.angleDelta.y < 0 ? 1 : -1)
            if (slot >= 1 && slot <= root.shown)
                ShellState.focusMonitorWorkspace(root.monitor, slot)
        }
    }

    // dots elementMoveSmall: position and size, with a slight overshoot.
    component SpatialAnimation: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }

    // dots elementMoveFast: opacity.
    component FadeAnimation: NumberAnimation {
        duration: Theme.motion(Tokens.durationEffects)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveEffects
    }

    // 22 px pill on slot `index` (dots TrailingIndicator): its two ends follow
    // the index at different speeds, so it stretches towards the new slot and
    // then contracts.
    component TrailingPill: Rectangle {
        id: pill

        required property int index
        required property bool vertical
        property real lead: index
        property real trail: index
        readonly property real position: Math.min(lead, trail) * Tokens.barWorkspaceWidth
            + Tokens.barWorkspaceActiveMargin
        readonly property real length: Math.abs(lead - trail) * Tokens.barWorkspaceWidth
            + Tokens.barWorkspaceActiveSize

        x: vertical ? (parent.width - width) / 2 : position
        y: vertical ? position : (parent.height - height) / 2
        width: vertical ? Tokens.barWorkspaceActiveSize : length
        height: vertical ? length : Tokens.barWorkspaceActiveSize
        radius: Tokens.barWorkspaceActiveSize / 2

        Behavior on lead {
            NumberAnimation {
                duration: Theme.motion(Tokens.barWorkspaceLeadDuration)
                easing.type: Easing.OutSine
            }
        }
        Behavior on trail {
            NumberAnimation {
                duration: Theme.motion(Tokens.barWorkspaceTrailDuration)
                easing.type: Easing.OutSine
            }
        }
    }
}
