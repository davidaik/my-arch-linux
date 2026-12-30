import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared/Tokens.js" as Tokens

// Left sidebar host — dots-hyprland `ii` SidebarLeft (SETTINGS-2, D-205).
//
// A dedicated full-height left-edge layer window (460 px, namespace
// `quickshell:sidebarLeft`) so Hyprland's `slide left` layer animation moves
// only the sidebar. Mirrors SidebarRight.qml (D-204): keep-loaded content
// Loader, OnDemand keyboard focus while open, GlobalFocusGrab click-outside
// dismissal, Esc close, and the sidebarLeft IPC handler + global shortcuts.
Scope {
    id: root

    readonly property bool open: ShellState.sidebarLeftOpen
    readonly property var sidebarScreen: ShellState.sidebarLeftScreen || ShellState.activeScreen

    PanelWindow {
        id: panelWindow
        visible: root.open
        screen: root.sidebarScreen

        function hide() {
            ShellState.closeSidebarLeft()
        }

        exclusiveZone: 0
        implicitWidth: Tokens.sidebarWidth
        WlrLayershell.namespace: "quickshell:sidebarLeft"
        WlrLayershell.keyboardFocus: root.open
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: true
            left: true
            bottom: true
        }

        onVisibleChanged: {
            if (visible) {
                GlobalFocusGrab.addDismissable(panelWindow)
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow)
            }
        }

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                panelWindow.hide()
            }
        }

        Loader {
            id: sidebarContentLoader
            active: root.open || ShellSettings.sidebarKeepLoaded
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
