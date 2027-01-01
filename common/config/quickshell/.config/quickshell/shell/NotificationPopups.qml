import QtQuick
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Notification popups (NOTIF-2, NOTIF-5, NOTIF-6, D-71, D-313; width 410 px per
// D-46): the grouped cards of the notification list, top right on the active
// monitor. ShellState decides which entries are popups and when they time out;
// closing one here leaves nothing behind in history. Never takes keyboard
// focus, and only the cards take pointer input.
PanelWindow {
    id: root

    readonly property bool hasPopups: ShellState.popupEntries.length > 0

    // Force-specific-monitor (SETTINGS-2, D-205 — dots notifications.
    // forceMonitor): when enabled and a matching screen exists, notifications
    // appear there instead of the active monitor.
    readonly property var forcedScreen: {
        if (!ShellSettings.notifForceMonitorEnable || ShellSettings.notifForceMonitorName === "")
            return null
        var screens = Quickshell.screens || []
        for (var i = 0; i < screens.length; i++) {
            if (String(screens[i].name || "") === ShellSettings.notifForceMonitorName)
                return screens[i]
        }
        return null
    }

    screen: forcedScreen || ShellState.activeScreen
    // Stays a moment longer so the last card can animate out.
    visible: hasPopups || lingerTimer.running
    onHasPopupsChanged: if (!hasPopups) lingerTimer.restart()

    Timer {
        id: lingerTimer
        interval: 600
    }

    anchors {
        top: true
        right: true
        bottom: true
    }
    // Keeps clear of the bar on whichever edge it sits, and of the dock.
    exclusiveZone: 0
    implicitWidth: Tokens.popupWidth
    color: "transparent"
    mask: Region {
        item: popupList.contentItem
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notifications"

    NotificationListView {
        id: popupList
        anchors {
            top: parent.top
            bottom: parent.bottom
            right: parent.right
            topMargin: Tokens.gapSmall
            rightMargin: Tokens.gapSmall
        }
        width: parent.width - Tokens.elevationMargin * 2
        popup: true
        notifications: ShellState.popupEntries
        onDismissRequested: (entry) => ShellState.dismissEntry(entry)
        onInvokeRequested: (entry) => ShellState.invokeEntry(entry)
        onActionRequested: (entry, identifier) =>
            ShellState.invokeAction(entry, identifier)
    }
}
