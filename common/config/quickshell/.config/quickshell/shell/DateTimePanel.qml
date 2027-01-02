import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Date and time panel (BAR-15, NOTIF-3, SHELL-2, D-311): the Calendar / To Do /
// Timer tabs on the left and the notification list on the right. Opened from the bar clock,
// Super+N and the control center's History toggle; the panel id stays
// "notifications" for the IPC. Same look as the control center (D-308).
// Closes on Esc (global shortcut, D-123), on a click outside or on the clock,
// and takes no keyboard focus on the calendar tab. To Do (text input) and Timer
// (shortcuts) take it on demand, as they did in the control center.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.panel === "notifications"

    screen: ShellState.panelScreen || ShellState.activeScreen
    visible: motion.shown
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Out of the clock and back into it (D-357).
    readonly property rect drawn: motion.drawn(panel.x, panel.y, panel.width, panel.height)
    readonly property point travel: {
        const t = Tokens.barTravel(barPosition, Tokens.panelTravel)
        return Qt.point(t.x, t.y)
    }
    SurfaceMotion {
        id: motion
        open: root.isOpen
        travel: root.travel
        pivot: Qt.point(
            !root.barVertical ? panel.x + panel.width / 2
                : Tokens.barIsRight(root.barPosition) ? panel.x + panel.width : panel.x,
            root.barVertical ? panel.y + panel.height / 2
                : Tokens.barIsBottom(root.barPosition) ? panel.y + panel.height : panel.y)
    }
    HyprlandWindow.opacity: motion.fade
    // Clicks pass through while it closes.
    mask: isOpen ? null : noInput
    Region { id: noInput }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen && ShellState.dateTimeTab !== 0
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-datetime"
    // Blurs the panel only, not its shadow (D-320).
    BackgroundEffect.blurRegion: Region {
        x: root.drawn.x
        y: root.drawn.y
        width: root.drawn.width
        height: root.drawn.height
        radius: Math.round(Tokens.controlPanelRadius * motion.scale)
    }

    // Centred on the bar like the clock group, on the inner side of whichever
    // edge the bar sits on (D-195).
    readonly property string barPosition: ShellState.barPosition
    readonly property bool barVertical: Tokens.barIsVertical(barPosition)
    readonly property real barOffset: Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact)
        + Tokens.gapSmall
    readonly property real panelX: !barVertical ? (width - panel.width) / 2
        : Tokens.barIsRight(barPosition) ? width - panel.width - barOffset
        : barOffset
    readonly property real panelY: barVertical ? (height - panel.height) / 2
        : Tokens.barIsBottom(barPosition) ? height - panel.height - barOffset
        : barOffset

    // Click outside closes the panel.
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    MovingItem {
        anchors.fill: parent
        motion: motion

        StyledRectangularShadow {
            target: panel
        }

        Rectangle {
            id: panel
            x: Math.round(root.panelX)
            y: Math.round(root.panelY)
            width: content.implicitWidth + Tokens.controlPanelPadding * 2
            height: content.implicitHeight + Tokens.controlPanelPadding * 2
            radius: Tokens.controlPanelRadius
            color: Theme.c.colLayer0
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            // Swallow clicks inside the panel.
            MouseArea {
                anchors.fill: parent
            }

            RowLayout {
                id: content
                anchors.fill: parent
                anchors.margins: Tokens.controlPanelPadding
                spacing: Tokens.controlPanelGap

                // Loaded on open, so the calendar always starts at today's month.
                // The size is fixed, so switching tabs does not resize the panel.
                Loader {
                    Layout.preferredWidth: Tokens.dateTimeTabsWidth
                    Layout.preferredHeight: Tokens.dateTimeCardHeight
                    active: motion.shown
                    focus: true
                    sourceComponent: DateTimeTabs {
                        focus: true
                    }
                }

                NotificationsCard {
                    Layout.preferredWidth: Tokens.dateTimeNotificationsWidth
                    Layout.fillHeight: true
                }
            }
        }
    }
}
