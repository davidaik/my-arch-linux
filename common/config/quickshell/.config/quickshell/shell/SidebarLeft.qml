import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Left sidebar host — dots-hyprland `ii` SidebarLeft (SETTINGS-2, D-205).
//
// A dedicated full-height left-edge layer window (460 px, namespace
// `quickshell:sidebarLeft`) that slides by itself
// (D-357). Mirrors SidebarRight.qml (D-204): keep-loaded content
// Loader, OnDemand keyboard focus while open, GlobalFocusGrab click-outside
// dismissal, Esc close, and the sidebarLeft IPC handler + global shortcuts.
Scope {
    id: root

    readonly property bool open: ShellState.sidebarLeftOpen
    readonly property var sidebarScreen: ShellState.sidebarLeftScreen || ShellState.activeScreen

    PanelWindow {
        id: panelWindow
        visible: motion.shown
        readonly property bool open: root.open
        screen: root.sidebarScreen

        function hide() {
            ShellState.closeSidebarLeft()
        }

        // Dots SidebarLeft spans the full screen height and covers the bar
        // (dots' bar uses ExclusionMode.Ignore so the sidebar is not pushed
        // below it). Without this the sidebar started below the bar and the
        // bar's left-side brightness scroll stayed reachable in the top-left
        // corner even with corner-open "Value scroll" off (D-209). Note:
        // fetching exclusiveZone would reset exclusionMode to Normal, so it
        // must not be set here.
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: Tokens.sidebarWidth
        WlrLayershell.namespace: "quickshell:sidebarLeft"
        // Blurs the panel only, not its shadow (D-320).
        BackgroundEffect.blurRegion: Region {
            x: panelWindow.drawn.x
            y: panelWindow.drawn.y
            width: panelWindow.drawn.width
            height: panelWindow.drawn.height
            radius: Tokens.controlSidebarRadius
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
            travel: Qt.point(-Tokens.sidebarTravel, 0)
        }
        HyprlandWindow.opacity: motion.fade
        // Clicks pass through while it closes.
        mask: open ? null : noInput
        Region { id: noInput }

        anchors {
            top: true
            left: true
            bottom: true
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
                    rightMargin: Tokens.elevationMargin
                }

                focus: root.open
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        panelWindow.hide()
                    }
                }

                sourceComponent: SidebarLeftContent {}
            }
        }
    }

    IpcHandler {
        target: "sidebarLeft"

        function toggle(): void {
            ShellState.toggleSidebarLeft(ShellState.activeScreen)
        }

        function close(): void {
            ShellState.closeSidebarLeft()
        }

        function open(): void {
            if (!root.open) {
                ShellState.openSidebarLeft(ShellState.activeScreen)
            }
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarLeftToggle"
        description: "Toggles left sidebar on press"
        onPressed: ShellState.toggleSidebarLeft(ShellState.activeScreen)
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarLeftOpen"
        description: "Opens left sidebar on press"
        onPressed: {
            if (!root.open) {
                ShellState.openSidebarLeft(ShellState.activeScreen)
            }
        }
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sidebarLeftClose"
        description: "Closes left sidebar on press"
        onPressed: ShellState.closeSidebarLeft()
    }
}
