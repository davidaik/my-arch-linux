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
// reserves 45 px. "plain": square, reserves 40 px. "islands": same geometry as
// float without the surface, 8 px thinner when compact (D-331); the input mask
// still covers the gaps, so the wheel and clicks work along the whole edge
// (D-324).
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
    // Auto-hide (SETTINGS-2, D-197 — dots bar.autoHide): hidden offscreen until
    // the pointer enters the thin edge strip or the revealed bar, with a smooth
    // slide. Tracking is done with plain MouseAreas (dots Bar.qml hoverRegion)
    // only while auto-hide is on — a window-wide HoverHandler grabs hover from
    // the bar's own MouseAreas and breaks bar interaction.
    readonly property bool autoHide: ShellSettings.barAutoHide
    property bool stripHovered: false
    property bool contentHovered: false
    readonly property bool revealed: !win.autoHide || win.stripHovered
        || win.contentHovered
    // Stationary input areas: the mask item must never be an item that moves
    // through an animated parent. Quickshell's Region only rebuilds the mask
    // when the item's own x/y/width/height change (Region.build uses
    // mapToScene and connects to the item's geometry signals only), so using
    // the translated `barSurface` left the mask stuck offscreen after turning
    // auto-hide off (D-197). revealedMask always sits at the bar's resting
    // footprint; auto-hide off simply means "always revealed".
    readonly property Item autoHideMaskItem: win.revealed ? revealedMask : hideStrip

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
    implicitWidth: win.vertical ? Tokens.barWindowHeight(ShellState.barStyle, ShellState.barCompact) : 0
    implicitHeight: win.vertical ? 0 : Tokens.barWindowHeight(ShellState.barStyle, ShellState.barCompact)
    color: "transparent"
    exclusionMode: visible ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: fullscreenOnMonitor ? 0
        : (win.autoHide ? 0 : Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact))
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-bar"
    mask: Region {
        item: win.autoHideMaskItem
    }

    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool fullscreenOnMonitor: {
        var ws = monitor ? monitor.activeWorkspace : null
        return ws ? !!ws.hasFullscreen : false
    }

    // Input area of the revealed bar at its resting position on the edge:
    // the bar surface footprint (float and islands are inset by barSurfaceTop),
    // matching barSurface's geometry in Bar.qml.
    Rectangle {
        id: revealedMask
        visible: false
        color: "transparent"
        readonly property real zone: Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact)
        readonly property real inset: Tokens.barSurfaceTop(ShellState.barStyle)
        x: win.vertical
            ? (win.right ? parent.width - zone : inset) : inset
        y: win.vertical
            ? inset : (win.bottom ? parent.height - zone : inset)
        width: win.vertical
            ? Tokens.barThickness(ShellState.barCompact) : parent.width - inset * 2
        height: win.vertical
            ? parent.height - inset * 2 : Tokens.barThickness(ShellState.barCompact)
    }

    // Thin transparent input region that reveals the hidden bar at the edge.
    Rectangle {
        id: hideStrip
        visible: win.autoHide
        color: "transparent"
        x: win.vertical ? (win.right ? parent.width - Tokens.barAutoHideStrip : 0) : 0
        y: win.vertical ? 0 : (win.bottom ? parent.height - Tokens.barAutoHideStrip : 0)
        width: win.vertical ? Tokens.barAutoHideStrip : parent.width
        height: win.vertical ? parent.height : Tokens.barAutoHideStrip

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onContainsMouseChanged: win.stripHovered = containsMouse
        }
    }

    Item {
        id: barHolder
        width: parent.width
        height: parent.height
        x: (win.autoHide && !win.revealed)
            ? (win.vertical ? (win.right ? parent.width : -parent.width) : 0) : 0
        y: (win.autoHide && !win.revealed)
            ? (win.vertical ? 0 : (win.bottom ? parent.height : -parent.height)) : 0

        Behavior on x {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        // Parent hover region as in dots Bar.qml: hover tracks while the bar
        // area is hovered without taking clicks (acceptedButtons: NoButton).
        // hoverEnabled is off unless auto-hide is on, so normal bar input is
        // untouched in the default (always-visible) mode.
        MouseArea {
            id: barHoverArea
            anchors.fill: parent
            hoverEnabled: win.autoHide
            acceptedButtons: Qt.NoButton
            onContainsMouseChanged: win.contentHovered = containsMouse

            Bar {
                id: bar
                anchors.fill: parent
                screen: win.screen
                monitor: win.monitor
                barWindow: win
            }
        }
    }
}
