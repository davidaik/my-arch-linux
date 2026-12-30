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
// workspaces.
Item {
    id: root

    property var monitor
    property var screen

    readonly property int shown: Tokens.barWorkspaceCount
    readonly property real cellWidth: Tokens.barWorkspaceWidth
    readonly property int activeWsId: {
        var ws = root.monitor ? root.monitor.activeWorkspace : null
        return ws ? Number(ws.id) : 1
    }
    readonly property int activeIndex: {
        var id = root.activeWsId
        return (id >= 1 && id <= root.shown) ? id - 1 : -1
    }
    readonly property var occupiedRuns: {
        var runs = []
        var start = -1
        for (var i = 0; i < root.shown; i++) {
            var occupied = root.isOccupied(i + 1)
            if (occupied && start < 0)
                start = i
            if ((!occupied || i === root.shown - 1) && start >= 0) {
                var end = occupied ? i : i - 1
                runs.push({
                    start: start,
                    length: end - start + 1
                })
                start = -1
            }
        }
        return runs
    }

    implicitWidth: strip.width
    implicitHeight: Tokens.barHeight

    function workspaceFor(id) {
        var list = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (var i = 0; i < list.length; i++) {
            var w = list[i]
            if (Number(w.id) === Number(id) && root.monitor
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

    function switchToHovered() {
        if (root.monitor && root.monitor.name)
            ShellState.focusMonitor(root.monitor.name)
        ShellState.focusWorkspace(Math.max(0, Math.min(root.shown - 1, workspaceMouse.hoverIndex)) + 1)
    }

    Item {
        id: strip
        anchors.centerIn: parent
        width: root.shown * root.cellWidth
        height: Tokens.barHeight

        // Occupied workspaces: merged secondary-container pills (alpha 0.6).
        Repeater {
            model: root.occupiedRuns

            delegate: Rectangle {
                id: occupiedPill
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                x: modelData.start * root.cellWidth
                width: modelData.length * root.cellWidth
                height: Tokens.barWorkspaceWidth
                radius: Tokens.radiusFull
                color: Theme.c.colSecondaryContainerMuted

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        // Active workspace: 22 px primary pill.
        Rectangle {
            visible: root.activeIndex >= 0
            anchors.verticalCenter: parent.verticalCenter
            x: root.activeIndex * root.cellWidth + Tokens.barWorkspaceActiveMargin
            width: Tokens.barWorkspaceActiveSize
            height: Tokens.barWorkspaceActiveSize
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary

            Behavior on x {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Hover indicator: 22 px primary state layer under the hovered slot.
        Rectangle {
            visible: workspaceMouse.containsMouse
            anchors.verticalCenter: parent.verticalCenter
            x: workspaceMouse.hoverIndex * root.cellWidth + Tokens.barWorkspaceActiveMargin
            width: Tokens.barWorkspaceActiveSize
            height: Tokens.barWorkspaceActiveSize
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary
            opacity: Tokens.stateHoverOpacity
        }

        // Slot contents: biggest-window app icon (18 px, colorized) or a dot.
        Repeater {
            model: root.shown

            delegate: Item {
                id: slot
                required property int index
                readonly property int wsId: index + 1
                readonly property bool occupied: root.isOccupied(wsId)
                readonly property string iconPath: root.appIconFor(wsId)

                x: index * root.cellWidth
                width: root.cellWidth
                height: parent.height

                Item {
                    anchors.centerIn: parent
                    width: Tokens.barWorkspaceIconSize
                    height: Tokens.barWorkspaceIconSize
                    visible: slot.iconPath !== ""

                    Image {
                        id: appImage
                        anchors.fill: parent
                        source: slot.iconPath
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
                        colorization: Tokens.barWorkspaceIconColorization
                        colorizationColor: root.iconColorFor(slot.wsId)
                        brightness: 0
                        maskEnabled: true
                        maskSource: circleMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    visible: slot.iconPath === ""
                    width: Tokens.barWorkspaceDotSize
                    height: Tokens.barWorkspaceDotSize
                    radius: Tokens.radiusFull
                    color: slot.occupied
                        ? Theme.c.colOnSecondaryContainer
                        : Theme.c.colOnLayer1Inactive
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
                Math.floor(mouseX / root.cellWidth)))
            : -1

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                ShellState.toggleOverlay("overview")
                return
            }
            root.switchToHovered()
        }

        onWheel: (wheel) => {
            ShellState.focusWorkspaceRelative(wheel.angleDelta.y < 0 ? 1 : -1)
        }
    }
}
