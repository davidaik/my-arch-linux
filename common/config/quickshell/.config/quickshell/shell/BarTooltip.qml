import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Tooltip of a bar item, shown while the item is hovered (D-344, D-348): a card
// with one or more BarTooltipPage. Used by BatteryTooltip and ResourceTooltip.
// The look follows the Wi-Fi and Bluetooth panels (D-340). It never takes
// keyboard focus and is masked to the card.
//
// It grows out of the hovered item and shrinks back into it (SurfaceMotion,
// D-357). If the item or page changes while it is shown, the card glides there
// (D-358). The window therefore spans the whole screen edge and only the card
// moves in it: moving the window itself would need the compositor every frame.
PanelWindow {
    id: root

    property bool open: false
    property var tooltipScreen: null
    // Centre of the hovered item in bar window coordinates.
    property real anchorX: 0
    property real anchorY: 0

    property Item currentPage: null
    property real minimumWidth: 0
    default property alias pages: pageHost.data

    // Changes are animated only while the tooltip is visible.
    readonly property bool gliding: motion.shown

    // Space around the card for its shadow.
    readonly property real shadowMargin: Tokens.elevationMargin
    readonly property string barPosition: ShellState.barPosition
    readonly property bool barVertical: Tokens.barIsVertical(barPosition)
    readonly property real barZone: Tokens.barExclusiveZone(
        ShellState.barStyle, ShellState.barCompact)

    // Centre of the hovered item along the bar. The bar window spans the same
    // screen edge as this one.
    property real anchor: barVertical ? anchorY : anchorX
    property real cardWidth: Math.max(minimumWidth,
        currentPage ? currentPage.implicitWidth : 0) + Tokens.controlPanelPadding * 2
    property real cardHeight: (currentPage ? currentPage.implicitHeight : 0)
        + Tokens.controlPanelPadding * 2

    component Glide: NumberAnimation {
        duration: Theme.motion(Tokens.durationMenu)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveEmphasizedDecel
    }
    Behavior on anchor { enabled: root.gliding; Glide {} }
    Behavior on cardWidth { enabled: root.gliding; Glide {} }
    Behavior on cardHeight { enabled: root.gliding; Glide {} }

    // The window has room for the largest page, so it keeps its size.
    function largest(property) {
        let size = 0
        for (const page of pageHost.children)
            size = Math.max(size, page[property] || 0)
        return Math.ceil(size) + Tokens.controlPanelPadding * 2 + shadowMargin * 2
    }

    // The card is centred on the item and stays gapMedium away from the screen
    // edges.
    function offsetAlongBar(size, available) {
        return Math.round(Math.max(Tokens.gapMedium,
            Math.min(available - size - Tokens.gapMedium, anchor - size / 2)))
    }

    screen: tooltipScreen ? tooltipScreen : ShellState.activeScreen
    visible: motion.shown
    anchors {
        top: root.barVertical || root.barPosition === Tokens.barPositionTop
        bottom: root.barVertical || root.barPosition === Tokens.barPositionBottom
        left: !root.barVertical || root.barPosition === Tokens.barPositionLeft
        right: !root.barVertical || root.barPosition === Tokens.barPositionRight
    }
    margins {
        top: root.barVertical ? 0 : root.barZone
        bottom: root.barVertical ? 0 : root.barZone
        left: root.barVertical ? root.barZone : 0
        right: root.barVertical ? root.barZone : 0
    }
    implicitWidth: Math.max(largest("implicitWidth"),
        minimumWidth + Tokens.controlPanelPadding * 2 + shadowMargin * 2)
    implicitHeight: largest("implicitHeight")
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property rect drawn: motion.drawn(
        card.x, card.y, card.width, card.height)
    readonly property point travel: {
        const t = Tokens.barTravel(barPosition, shadowMargin)
        return Qt.point(t.x, t.y)
    }
    SurfaceMotion {
        id: motion
        open: root.open
        closedScale: Tokens.tooltipClosedScale
        travel: root.travel
        // The bar-side edge of the card, next to the item.
        pivot: root.barVertical
            ? Qt.point(root.barPosition === Tokens.barPositionRight ? card.x + card.width : card.x,
                Math.max(card.y, Math.min(card.y + card.height, root.anchor)))
            : Qt.point(Math.max(card.x, Math.min(card.x + card.width, root.anchor)),
                root.barPosition === Tokens.barPositionBottom ? card.y + card.height : card.y)
    }
    HyprlandWindow.opacity: motion.fade

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-popup"
    // Blurs the card only, not its shadow (D-320).
    BackgroundEffect.blurRegion: Region {
        x: root.drawn.x
        y: root.drawn.y
        width: root.drawn.width
        height: root.drawn.height
        radius: Math.round(Tokens.controlPanelRadius * motion.scale)
    }
    // Lets clicks through while it closes.
    mask: Region {
        item: root.open ? card : null
    }

    MovingItem {
        anchors.fill: parent
        motion: motion

        StyledRectangularShadow {
            target: card
        }

        Rectangle {
            id: card

            x: !root.barVertical
                ? root.offsetAlongBar(width, root.screen ? root.screen.width : 0)
                : root.barPosition === Tokens.barPositionRight
                    ? root.width - root.shadowMargin - width : root.shadowMargin
            y: root.barVertical
                ? root.offsetAlongBar(height, root.screen ? root.screen.height : 0)
                : root.barPosition === Tokens.barPositionBottom
                    ? root.height - root.shadowMargin - height : root.shadowMargin
            width: Math.round(root.cardWidth)
            height: Math.round(root.cardHeight)
            radius: Tokens.controlPanelRadius
            color: Theme.c.colLayer0
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            // Clips the pages while the card changes its size.
            Item {
                id: pageHost
                anchors.fill: parent
                anchors.margins: Tokens.controlPanelPadding
                clip: true
            }
        }
    }
}
