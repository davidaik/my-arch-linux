import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// One bar per active monitor (SHELL-3, BAR-1, BAR-14, D-20, D-71, D-170, D-195
// — dots-hyprland bar geometry).
//
// The bar can sit on any screen edge: top (default, BAR-1), bottom, left or
// right (SETTINGS-2, D-195). Horizontal positions are 40 px high and full
// width; left/right positions are 40 px wide and full height (vertical layout
// in Bar.qml). Default style "hug": 23 px rounded inner corners (RoundCorner
// decorators on the screen-facing inner edge) and no border, reserves 40 px.
// "float": the 40 px surface is inset 5 px, radius 18 and a 1 px border,
// reserves 45 px. "plain": square, reserves 40 px.
// The layer window is always screenRounding (23 px) thicker than the surface so
// the hug corners can be drawn; the input mask still covers only the surface.
// While a window is fullscreen on this monitor the bar hides (visible false,
// exclusive zone 0) and returns when fullscreen ends (BAR-14, D-71).

PanelWindow {
    id: win

    property var modelData

    readonly property string position: ShellState.barPosition
    readonly property bool vertical: Tokens.barIsVertical(position)
    readonly property bool bottom: Tokens.barIsBottom(position)
    readonly property bool right: Tokens.barIsRight(position)

    screen: modelData
    visible: !fullscreenOnMonitor
    // Vertical bars anchor to both top and bottom so the layer surface fills
    // the screen height; horizontal bars anchor left and right for full width.
    anchors {
        top: win.vertical ? true : !win.bottom
        bottom: win.vertical ? true : win.bottom
        left: win.vertical ? !win.right : true
        right: win.vertical ? win.right : true
    }
    implicitWidth: win.vertical ? Tokens.barWindowHeight(ShellState.barStyle) : 0
    implicitHeight: win.vertical ? 0 : Tokens.barWindowHeight(ShellState.barStyle)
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
