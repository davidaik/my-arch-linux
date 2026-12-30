import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// One top bar per active monitor (SHELL-3, BAR-1, BAR-14, D-20, D-71, D-170 —
// dots-hyprland bar geometry).
//
// The surface is always 40 px high. Default style "hug": full width with 23 px
// rounded bottom corners (RoundCorner decorators below the surface) and no
// border, reserves 40 px. "float": the 40 px surface is inset 5 px, radius 18
// and a 1 px border, reserves 45 px. "plain": full-width square, reserves 40 px.
// The layer window is always screenRounding (23 px) taller than the surface so
// the hug corners can be drawn; the input mask still covers only the surface.
// While a window is fullscreen on this monitor the bar hides (visible false,
// exclusive zone 0) and returns when fullscreen ends (BAR-14, D-71).

PanelWindow {
    id: win

    property var modelData

    screen: modelData
    visible: !fullscreenOnMonitor
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Tokens.barWindowHeight(ShellState.barStyle)
    color: "transparent"
    exclusionMode: visible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: fullscreenOnMonitor ? 0
        : Tokens.barExclusiveZone(ShellState.barStyle)
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-bar"
    mask: Region {
        item: bar.maskItem
    }

    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool fullscreenOnMonitor: {
        var ws = monitor ? monitor.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    Bar {
        id: bar
        anchors.fill: parent
        screen: win.screen
        monitor: win.monitor
        barWindow: win
    }
}
