import QtQuick
import Quickshell.Services.Notifications

// One notification of the history (NOTIF-2, NOTIF-3, D-313). Follows the live
// notification while its app keeps it open, so replaced text, icons and
// actions show up; `saved` holds the last content once it is closed or was
// read back from disk. An object, not a JS record: QML copies plain records
// when a view delegate reads them, so they cannot be compared by identity.
QtObject {
    id: root

    property Notification n: null
    property var saved: ({})
    property real time: 0
    property bool unread: false
    // Shown as a popup until it times out or is dismissed.
    property bool popup: false
    // The pointer is on its popup: the timeout waits.
    property bool hovered: false
    property int defaultTimeout: 7000

    readonly property string appName: n ? n.appName : String(saved.appName || "")
    readonly property string appIcon: n ? n.appIcon : String(saved.appIcon || "")
    readonly property string summary: n ? n.summary : String(saved.summary || "")
    readonly property string body: n ? n.body : String(saved.body || "")
    readonly property string image: n ? n.image : String(saved.image || "")
    readonly property int urgency: n ? n.urgency
        : Number(saved.urgency === undefined ? NotificationUrgency.Normal : saved.urgency)
    readonly property bool isTransient: n ? n.transient : false
    readonly property bool hasDefaultAction: {
        var list = n ? n.actions : []
        for (var i = 0; i < list.length; i++) {
            if (list[i].identifier === "default")
                return true
        }
        return false
    }
    // Actions shown as buttons; "default" belongs to the card itself.
    readonly property var actions: {
        var list = n ? n.actions : []
        var out = []
        for (var i = 0; i < list.length; i++) {
            if (list[i].identifier !== "default")
                out.push({ identifier: list[i].identifier, text: list[i].text })
        }
        return out
    }

    // expireTimeout is in milliseconds: below 0 the app leaves it to us, 0
    // means never. Critical popups stay until dismissed (NOTIF-2).
    readonly property int timeout: {
        var t = n ? n.expireTimeout : -1
        return t < 0 ? defaultTimeout : (t === 0 ? 0 : Math.max(1000, t))
    }

    signal edited()
    signal timedOut()
    signal closedByApp()

    onSummaryChanged: contentChanged()
    onBodyChanged: contentChanged()

    function contentChanged() {
        if (timer.running)
            timer.restart()
        edited()
    }

    function snapshot() {
        // image://qsimage only lives as long as the notification.
        return {
            appName: appName, appIcon: appIcon, summary: summary, body: body,
            image: image.indexOf("image://qsimage") === 0 ? "" : image,
            urgency: urgency
        }
    }

    // Keep the content and let go of the notification.
    function detach() {
        saved = snapshot()
        n = null
    }

    readonly property Timer timer: Timer {
        interval: Math.max(1, root.timeout)
        running: root.popup && !root.hovered && root.timeout > 0
            && root.urgency !== NotificationUrgency.Critical
        onTriggered: root.timedOut()
    }

    readonly property Connections closeWatcher: Connections {
        target: root.n
        function onClosed(reason) {
            root.closedByApp()
        }
    }
}
