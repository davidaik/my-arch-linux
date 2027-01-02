import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Control-center host — dots-hyprland `ii` SidebarRight (CC-1, D-172, D-204).
//
// A dedicated right-edge layer window (460 px wide, as tall as its content and
// at the bar's end of the edge — D-311; namespace
// `quickshell:sidebarRight`) that slides by itself
// (D-357). Mirrors dots: keep-loaded content Loader, OnDemand
// keyboard focus while open, GlobalFocusGrab click-outside dismissal, Esc
// close, and the sidebarRight IPC handler + global shortcuts.
Scope {
    id: root

    readonly property bool open: ShellState.panel === "control"
    readonly property var sidebarScreen: ShellState.panelScreen || ShellState.activeScreen

    readonly property bool barBottom: Tokens.barIsBottom(ShellState.barPosition)
    readonly property real maxHeight: (sidebarScreen ? sidebarScreen.height : 0)
        - (Tokens.barIsVertical(ShellState.barPosition) ? 0
            : Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact))

    PanelWindow {
        id: panelWindow
        visible: motion.shown
        readonly property bool open: root.open
        screen: root.sidebarScreen

        function hide() {
            ShellState.closePanel()
        }

        exclusiveZone: 0
        implicitWidth: Tokens.sidebarWidth
        implicitHeight: Math.max(1, Math.min(root.maxHeight,
            sidebarContentLoader.implicitHeight + Tokens.controlSidebarMargin * 2))
        WlrLayershell.namespace: "quickshell:sidebarRight"
        // Blurs the panel only, not its shadow (D-320).
        BackgroundEffect.blurRegion: Region {
            x: panelWindow.drawn.x
            y: panelWindow.drawn.y
            width: panelWindow.drawn.width
            height: panelWindow.drawn.height
            radius: Tokens.controlPanelRadius
        }
        WlrLayershell.keyboardFocus: root.open
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        // Slides with its shadow and blur (D-357).
        readonly property rect drawn: motion.drawn(sidebarContentLoader.x,
            sidebarContentLoader.y, sidebarContentLoader.width, sidebarContentLoader.height)
        SurfaceMotion {
            id: motion
            open: root.open
            slide: true
            travel: Qt.point(Tokens.sidebarTravel, 0)
        }
        HyprlandWindow.opacity: motion.fade
        // Clicks pass through while it closes.
        mask: open ? null : noInput
        Region { id: noInput }

        anchors {
            top: !root.barBottom
            right: true
            bottom: root.barBottom
        }

        // The grab ends at once, not when the window unmaps: a late
        // dismissal would close the panel opened after this one.
        function updateGrab() {
            if (visible && open) {
                GlobalFocusGrab.addDismissable(panelWindow)
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow)
            }
        }
        onVisibleChanged: updateGrab()
        onOpenChanged: updateGrab()

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                panelWindow.hide()
            }
        }

        MovingItem {
            anchors.fill: parent
            motion: motion

            Loader {
                id: sidebarContentLoader
                active: motion.shown || ShellSettings.sidebarKeepLoaded
                anchors {
                    fill: parent
                    margins: Tokens.controlSidebarMargin
                    leftMargin: Tokens.elevationMargin
                }

                focus: root.open
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        panelWindow.hide()
                    }
                }

                sourceComponent: ControlCenter {}
            }
        }
    }

    IpcHandler {
        target: "sidebarRight"

        function toggle(): void {
            ShellState.togglePanel("control", ShellState.activeScreen, -1)
        }

        function close(): void {
            ShellState.closePanel()
        }

        function open(): void {
            if (!root.open) {
                ShellState.togglePanel("control", ShellState.activeScreen, -1)
            }
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarRightToggle"
        description: "Toggles right sidebar on press"
        onPressed: ShellState.togglePanel("control", ShellState.activeScreen, -1)
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarRightOpen"
        description: "Opens right sidebar on press"
        onPressed: {
            if (!root.open) {
                ShellState.togglePanel("control", ShellState.activeScreen, -1)
            }
        }
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarRightClose"
        description: "Closes right sidebar on press"
        onPressed: ShellState.closePanel()
    }
}
