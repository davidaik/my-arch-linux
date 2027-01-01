import QtQuick
import Quickshell
import "Tokens.js" as Tokens

// Scrollable grouped notification list — dots-hyprland NotificationListView
// (D-219), adapted to our ShellState entry model. `notifications` is a flat
// list of entries, newest first; it groups them by appName and renders one
// NotificationGroup per app. The model is the list of app names, so a group
// keeps its card (and stays expanded) while its notifications change (D-313).
StyledListView {
    id: root

    property var notifications: []
    property bool popup: false
    // Joined rows with a cookie-shaped icon (date and time panel, D-308).
    property bool connected: false

    signal dismissRequested(var entry)
    signal invokeRequested(var entry)
    signal actionRequested(var entry, string identifier)

    // For the relative times.
    property real now: Date.now()
    onNotificationsChanged: now = Date.now()
    Timer {
        interval: 20000
        repeat: true
        running: root.visible && root.count > 0
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    spacing: Tokens.notificationPopupGap

    readonly property var groups: {
        var list = root.notifications || []
        var names = []
        var byName = Object.create(null)
        for (var i = 0; i < list.length; i++) {
            var name = list[i].appName || "Notification"
            if (!byName[name]) {
                byName[name] = []
                names.push(name)
            }
            byName[name].push(list[i])
        }
        return { names: names, byName: byName }
    }

    model: ScriptModel {
        values: root.groups.names
    }
    delegate: NotificationGroup {
        required property string modelData
        required property int index
        // Undefined once the group is gone; the card then keeps its last
        // entries while it animates out.
        readonly property var current: root.groups.byName[modelData]
        onCurrentChanged: if (current) entries = current
        Component.onCompleted: if (current) entries = current

        view: root
        listIndex: index
        now: root.now
        connected: root.connected
        firstRow: index === 0
        lastRow: index === root.count - 1
        width: root.width
        popup: root.popup
        appName: modelData
        onDismissRequested: (entry) => root.dismissRequested(entry)
        onInvokeRequested: (entry) => root.invokeRequested(entry)
        onActionRequested: (entry, identifier) =>
            root.actionRequested(entry, identifier)
    }
}
