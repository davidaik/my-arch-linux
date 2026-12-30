import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "shared"
import "shared/Tokens.js" as Tokens

// Notification popups (NOTIF-2, NOTIF-6, D-71; popup width 410 px per D-46):
// stacked on the active monitor; app icon, app name, summary, body, urgency
// styling and a close button; click invokes the default action and dismisses;
// normal popups time out, critical ones stay until dismissed; never takes
// keyboard focus. DND and a fullscreen window on the active monitor suppress
// popups (the notification is still recorded in history — ShellState).
PanelWindow {
    id: root

    property int nextKey: 1
    property var popups: []

    function addPopup(entry, show) {
        if (!show || !entry)
            return
        var next = popups.slice()
        next.push({
            key: nextKey,
            entry: entry,
            critical: entry.urgency === NotificationUrgency.Critical
        })
        nextKey = nextKey + 1
        popups = next
    }

    function removePopup(key) {
        var next = []
        for (var i = 0; i < popups.length; i++) {
            if (popups[i].key !== key)
                next.push(popups[i])
        }
        popups = next
    }

    // Close the popup of a dismissed entry (D-167): ShellState.entryDismissed
    // fires from dismissEntry, so a warning dismissed by its source (battery
    // charger connected, POWER-6) or from the history panel disappears
    // immediately — critical popups do not time out (NOTIF-2).
    function removeEntry(entry) {
        var next = []
        for (var i = 0; i < popups.length; i++) {
            if (popups[i].entry !== entry)
                next.push(popups[i])
        }
        if (next.length !== popups.length)
            popups = next
    }

    function dismissPopup(popup, invokeAction) {
        removePopup(popup.key)
        if (invokeAction)
            ShellState.invokeEntry(popup.entry)
        else
            ShellState.dismissEntry(popup.entry)
    }

    Connections {
        target: ShellState
        function onNotificationArrived(entry, showPopup) {
            root.addPopup(entry, showPopup)
        }
        function onEntryDismissed(entry) {
            root.removeEntry(entry)
        }
    }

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
    visible: popups.length > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: Tokens.barExclusiveZone(ShellState.barStyle) + Tokens.gapMedium
        right: Tokens.gapMedium
    }
    implicitWidth: Tokens.popupWidth
    implicitHeight: Math.max(1, popupColumn.implicitHeight + Tokens.gapMedium * 2)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notifications"

    ColumnLayout {
        id: popupColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.gapMedium
        spacing: Tokens.gapMedium

        Repeater {
            model: root.popups

            delegate: Rectangle {
                id: popup
                required property var modelData
                readonly property var entry: modelData.entry
                readonly property bool critical: modelData.critical

                Layout.fillWidth: true
                implicitHeight: popupRow.implicitHeight + Tokens.gapLarge * 2
                radius: Tokens.radiusLarge
                color: critical ? Theme.c.colErrorContainer : Theme.c.colLayer0
                border.width: Tokens.borderWidth
                border.color: critical ? Theme.c.colError : Theme.c.colLayer0Border

                // Normal popups time out; critical ones stay until dismissed
                // (NOTIF-2). A timed-out popup leaves the notification in
                // history (NOTIF-3).
                Timer {
                    // Default timeout when the notification does not set
                    // one (dots notifications.timeout, D-205).
                    interval: {
                        var t = popup.entry.n ? popup.entry.n.expireTimeout : 0
                        if (!t || t <= 0)
                            return ShellSettings.notifTimeout
                        return Math.max(1000, t * 1000)
                    }
                    running: !popup.critical
                    repeat: false
                    onTriggered: root.removePopup(popup.modelData.key)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dismissPopup(popup.modelData, true)
                }

                RowLayout {
                    id: popupRow
                    anchors.fill: parent
                    anchors.margins: Tokens.gapLarge
                    spacing: Tokens.gapMedium

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        Layout.alignment: Qt.AlignTop
                        radius: Tokens.radiusSmall
                        color: popup.critical ? Theme.c.colError : Theme.c.colLayer1

                        Image {
                            id: appIconImage
                            anchors.fill: parent
                            anchors.margins: 5
                            source: popup.entry.appIcon
                                ? Quickshell.iconPath(popup.entry.appIcon, true) : ""
                            visible: source !== ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !appIconImage.visible
                            name: popup.critical ? "priority_high" : "notifications"
                            size: Tokens.iconSize
                            color: popup.critical ? Theme.c.colOnError : Theme.c.colSubtext
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.gapTiny

                        Text {
                            Layout.fillWidth: true
                            visible: popup.entry.appName !== ""
                            text: popup.entry.appName
                            elide: Text.ElideRight
                            color: popup.critical ? Theme.c.colOnErrorContainer : Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                            font.weight: Tokens.weightTitle
                            textFormat: Text.PlainText
                        }

                        Text {
                            Layout.fillWidth: true
                            text: popup.entry.summary || popup.entry.appName || "Notification"
                            elide: Text.ElideRight
                            color: popup.critical ? Theme.c.colOnErrorContainer : Theme.c.colOnLayer0
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightTitle
                            textFormat: Text.PlainText
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: popup.entry.body !== ""
                            text: popup.entry.body
                            maximumLineCount: 3
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            color: popup.critical ? Theme.c.colOnErrorContainer : Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }

                    // Close button (touch target 44 px, DESIGN-15)
                    Item {
                        Layout.preferredWidth: Tokens.touchTarget
                        Layout.preferredHeight: Tokens.touchTarget
                        Layout.alignment: Qt.AlignTop

                        Rectangle {
                            anchors.centerIn: parent
                            width: 32
                            height: 32
                            radius: Tokens.radiusFull
                            color: closeMouse.containsMouse
                                ? (popup.critical ? Theme.c.colErrorActive : Theme.c.colLayer1Hover)
                                : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Tokens.iconSize
                                color: popup.critical ? Theme.c.colOnErrorContainer : Theme.c.colSubtext
                            }
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.dismissPopup(popup.modelData, false)
                        }
                    }
                }
            }
        }
    }
}
