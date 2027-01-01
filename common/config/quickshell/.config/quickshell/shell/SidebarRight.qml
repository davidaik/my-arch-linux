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
// `quickshell:sidebarRight`) so Hyprland's `slide right` layer animation moves
// only the sidebar. Mirrors dots: keep-loaded content Loader, OnDemand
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
        visible: root.open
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
            item: sidebarContentLoader
            radius: Tokens.controlPanelRadius
        }
        WlrLayershell.keyboardFocus: root.open
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: !root.barBottom
            right: true
            bottom: root.barBottom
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
