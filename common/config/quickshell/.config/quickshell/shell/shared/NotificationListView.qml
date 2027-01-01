import QtQuick
import Quickshell
import "Tokens.js" as Tokens

// Scrollable grouped notification list — dots-hyprland NotificationListView
// (D-219), adapted to our ShellState entry model. `notifications` is a flat
// list of entries; it groups them by appName (newest group first) and renders
// one NotificationGroup per app.
StyledListView {
    id: root

    property var notifications: []
    property bool popup: false
    // Joined rows with a cookie-shaped icon (date and time panel, D-308).
    property bool connected: false

    signal dismissRequested(var entry)
    signal invokeRequested(var entry)

    spacing: 3

    readonly property var groups: {
        var list = root.notifications || []
        var order = []
        var byName = ({})
        for (var i = 0; i < list.length; i++) {
            var e = list[i]
            var name = String(e.appName || "Notification")
            if (!byName[name]) {
                byName[name] = {
                    appName: name,
                    appIcon: String(e.appIcon || ""),
                    time: e.time,
                    entries: []
                }
                order.push(name)
            }
            byName[name].entries.push(e)
        }
        var out = []
        for (var j = 0; j < order.length; j++)
            out.push(byName[order[j]])
        return out
    }

    model: ScriptModel {
        values: root.groups
    }
    delegate: NotificationGroup {
        required property var modelData
        required property int index
        connected: root.connected
        firstRow: index === 0
        lastRow: index === root.groups.length - 1
        width: ListView.view ? ListView.view.width : 0
        popup: root.popup
        appName: modelData.appName
        appIcon: modelData.appIcon
        time: modelData.time
        entries: modelData.entries
        onDismissRequested: (entry) => root.dismissRequested(entry)
        onInvokeRequested: (entry) => root.invokeRequested(entry)
    }
}
