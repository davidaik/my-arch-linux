import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../shared"
import "../shared/Tokens.js" as Tokens

// One top bar per active monitor (SHELL-3, BAR-1, BAR-14, D-20, D-71).
//
// Floating pill bar by default: 40 px content, 5 px outer gap, pill ends,
// layer 0 surface with blur from Hyprland, reserves 50 px so tiled windows do
// not overlap it. The solid full-width style (bar settings, Phase 7) removes
// the gaps and the pill radius and reserves 40 px. While a window is fullscreen
// on this monitor the bar hides (visible false, exclusive zone 0) and returns
// when fullscreen ends (BAR-14, D-71).

PanelWindow {
    id: barWindow

    property var modelData

    screen: modelData
    visible: !fullscreenOnMonitor
    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: floating ? Tokens.barOuterGap : 0
        left: floating ? Tokens.barOuterGap : 0
        right: floating ? Tokens.barOuterGap : 0
    }
    implicitHeight: Tokens.barHeight
    color: "transparent"
    exclusionMode: visible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: fullscreenOnMonitor ? 0
        : (floating ? Tokens.barTotalHeight : Tokens.barHeight)
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-bar"

    readonly property bool floating: ShellState.barFloating
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool fullscreenOnMonitor: {
        var ws = monitor ? monitor.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    Bar {
        id: bar
        anchors.fill: parent
        screen: barWindow.screen
        monitor: barWindow.monitor
        barWindow: barWindow
        floating: barWindow.floating
    }
}
