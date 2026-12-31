import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Notification history panel (NOTIF-3, BAR-12, SHELL-2): newest-first list of
// received notifications with app, summary, body and time; individual dismiss
// and clear-all; opened/toggled from the bar bell (or Super+N); closes on Esc,
// by clicking outside or by clicking the bell again — never steals keyboard
// focus (WlrKeyboardFocus.None + click-outside scrim; Esc via the global
// shortcut — D-123). Do Not Disturb toggle state
// lives here and in the control center (NOTIF-4; full CC toggle in Phase 7).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.panel === "notifications"

    screen: ShellState.panelScreen || ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notification-history"

    readonly property real panelWidth: Math.min(Tokens.popupWidth, width - Tokens.gapHuge * 2)
    readonly property real panelX: {
        var sw = width
        var ax = ShellState.panelAnchorX
        if (ax === undefined || ax < 0)
            return sw - panelWidth - Tokens.gapMedium
        return Math.max(Tokens.gapMedium, Math.min(sw - panelWidth - Tokens.gapMedium, ax - panelWidth + 28))
    }
    readonly property real panelY: Tokens.barExclusiveZone(ShellState.barStyle)
        + Tokens.gapSmall

    onIsOpenChanged: {
        if (isOpen)
            ShellState.unread = 0
    }

    // Click-outside layer. Panels never take keyboard focus (WlrKeyboardFocus.None,
    // no focus grab); Esc closes any open surface through the non-consuming
    // Hyprland Escape bind + quickshell's GlobalShortcut (SHELL-2, D-123).
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Rectangle {
        id: panel
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: Math.min(480, root.height - y - Tokens.gapHuge)
        radius: Tokens.radiusNormal
        color: Theme.c.colLayer1
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer1Border

        // swallow clicks inside the panel
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                MaterialSymbol {
                    text: ShellState.dnd ? "notifications_off" : "notifications"
                    iconSize: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer1
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                }

                ShellButton {
                    compact: true
                    icon: "delete_sweep"
                    text: "Clear all"
                    enabled: ShellState.history.length > 0
                    onClicked: ShellState.clearHistory()
                }
            }

            // Do Not Disturb state (NOTIF-4); the control center toggle is
            // wired in Phase 7 to the same ShellState.dnd.
            Switch {
                Layout.fillWidth: true
                text: "Do Not Disturb"
                checked: ShellState.dnd
                onToggled: (value) => ShellState.setDnd(value)
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.c.colOutlineVariant
            }

            // Dots shared NotificationListView/NotificationGroup/NotificationItem
            // (D-219): grouped by app, right-click expands, drag/middle-click
            // dismisses, single click invokes.
            NotificationListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                notifications: ShellState.history
                onDismissRequested: (entry) => ShellState.dismissEntry(entry)
                onInvokeRequested: (entry) => ShellState.invokeEntry(entry)
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: ShellState.history.length === 0
                spacing: Tokens.gapSmall

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: "notifications_none"
                    iconSize: 32
                    color: Theme.c.colSubtext
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No notifications"
                    color: Theme.c.colSubtext
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                }
            }
        }
    }
}
