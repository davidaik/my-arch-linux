import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens
import "NotificationText.js" as NotificationText

// Card with the notifications of one app — dots-hyprland NotificationGroup
// (D-219, D-313) in Material 3 Expressive (D-314): app and time on top, a cookie
// icon and, when everything on it is critical, the error container colours. `entries` is a list of NotificationEntry objects for
// `appName`, newest first. Right-click or the chevron expands; a swipe or
// middle click dismisses the group. Clicking a single notification invokes it,
// or expands it when it only offers action buttons; clicking a group expands it.
Item {
    id: root

    property var entries: []
    property string appName: ""
    readonly property var newest: entries.length > 0 ? entries[0] : null
    property var view: null
    property int listIndex: -1
    property real now: Date.now()
    property bool expanded: false
    property bool popup: false
    property real padding: 10
    // Part of a joined list (date and time panel, D-308): 16 px corners at the ends
    // of the list, 4 px between rows, layer 3.
    property bool connected: false
    property bool firstRow: true
    property bool lastRow: true

    readonly property int notificationCount: entries ? entries.length : 0
    readonly property bool multipleNotifications: notificationCount > 1
    readonly property bool isCritical: {
        for (var i = 0; i < notificationCount; i++) {
            if (entries[i].urgency === NotificationUrgency.Critical)
                return true
        }
        return false
    }
    // A mixed group only marks its icon and the critical items.
    readonly property bool criticalCard: notificationCount > 0
        && entries.every(e => e.urgency === NotificationUrgency.Critical)

    // Signals decouple the shared widget from the shell singletons (D-219).
    signal dismissRequested(var entry)
    signal invokeRequested(var entry)
    signal actionRequested(var entry, string identifier)

    implicitHeight: background.implicitHeight

    // A popup does not time out under the pointer.
    HoverHandler {
        id: hover
        enabled: root.popup
        onHoveredChanged: root.syncHover()
    }
    onEntriesChanged: syncHover()
    function syncHover() {
        if (!popup)
            return
        for (var i = 0; i < entries.length; i++)
            entries[i].hovered = hover.hovered
    }

    function toggleExpanded() {
        root.expanded = !root.expanded
    }
    function dismissAll() {
        var list = entries.slice()
        for (var i = 0; i < list.length; i++)
            root.dismissRequested(list[i])
    }

    SwipeDismiss {
        id: swipe
        anchors.fill: parent
        view: root.view
        listIndex: root.listIndex
        interactive: !root.expanded
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onDismissed: root.dismissAll()

        onClicked: (mouse) => {
            if (moved)
                return
            if (mouse.button === Qt.RightButton)
                root.toggleExpanded()
            else if (mouse.button === Qt.MiddleButton)
                swipe.dismiss(false)
            else if (root.multipleNotifications || (root.newest
                    && !root.newest.hasDefaultAction
                    && root.newest.actions.length > 0))
                root.toggleExpanded()
            else if (root.newest)
                root.invokeRequested(root.newest)
        }
    }

    StyledRectangularShadow {
        target: background
        visible: root.popup
    }
    Rectangle {
        id: background
        anchors.left: parent.left
        anchors.leftMargin: swipe.offset
        width: parent.width
        radius: Tokens.notificationPopupRadius
        color: root.criticalCard ? Theme.c.colErrorContainer
            : (root.popup ? Theme.c.colBackgroundSurfaceContainer
                : (root.connected ? Theme.c.colLayer3Base : Theme.c.colLayer2))
        topLeftRadius: !root.connected ? radius
            : (root.firstRow ? Tokens.controlNotificationOuterRadius
                : Tokens.controlNotificationInnerRadius)
        topRightRadius: topLeftRadius
        bottomLeftRadius: !root.connected ? radius
            : (root.lastRow ? Tokens.controlNotificationOuterRadius
                : Tokens.controlNotificationInnerRadius)
        bottomRightRadius: bottomLeftRadius
        clip: true
        implicitHeight: row.implicitHeight + root.padding * 2

        Behavior on anchors.leftMargin {
            enabled: !swipe.dragging && !swipe.leaving
            NumberAnimation {
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        // The only height animation of the card; its content just appears.
        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }

        RowLayout {
            id: row
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.padding
            spacing: 10

            NotificationAppIcon {
                Layout.alignment: Qt.AlignTop
                Layout.fillWidth: false
                appIcon: root.newest ? root.newest.appIcon : ""
                // A group shows its app; pictures go beside the items.
                image: root.newest && (!root.multipleNotifications
                    || isThemeIcon(root.newest.image)) ? root.newest.image : ""
                summary: root.newest ? root.newest.summary : ""
                urgency: root.isCritical ? NotificationUrgency.Critical
                    : NotificationUrgency.Normal
            }

            ColumnLayout {
                Layout.fillWidth: true
                // Leaves room for the first item's picture below the app icon.
                spacing: !root.multipleNotifications ? 2 : !root.expanded ? 0
                    : (notificationsColumn.itemAtIndex(0)?.hasPicture ? 20 : 6)

                StyledText {
                    Layout.fillWidth: true
                    Layout.rightMargin: expandButton.width + 8
                    Layout.preferredHeight: root.multipleNotifications
                        ? expandButton.height : implicitHeight
                    elide: Text.ElideRight
                    text: root.appName + (root.newest ? " · "
                        + NotificationText.friendlyTime(root.newest.time, root.now)
                        : "")
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    font.variableAxes: Tokens.roundedAxes(
                        root.multipleNotifications ? Tokens.weightEmphasized
                            : Tokens.weightMedium)
                    color: root.criticalCard ? Theme.c.colOnErrorContainer
                        : Theme.c.colOnLayer1
                }

                StyledListView {
                    id: notificationsColumn
                    Layout.fillWidth: true
                    Layout.preferredHeight: contentHeight
                    implicitHeight: contentHeight
                    interactive: false
                    // Leaves the wheel to the list around the group.
                    fasterTouchpadScroll: false
                    spacing: root.expanded ? 5 : 3
                    model: ScriptModel {
                        values: root.expanded ? root.entries
                            : root.entries.slice(0, 2)
                    }
                    delegate: NotificationItem {
                        required property int index
                        required property var modelData
                        view: notificationsColumn
                        listIndex: index
                        width: notificationsColumn.width
                        entry: modelData
                        expanded: root.expanded
                        popup: root.popup
                        criticalCard: root.criticalCard
                        titleInset: onlyNotification ? expandButton.width + 8 : 0
                        onlyNotification: root.notificationCount === 1
                        opacity: (!root.expanded && index === 1
                            && root.notificationCount > 2
                            && !isCritical) ? 0.5 : 1
                        onDismissRequested: (entry) =>
                            root.dismissRequested(entry)
                        onInvokeRequested: (entry) =>
                            root.invokeRequested(entry)
                        onActionRequested: (entry, identifier) =>
                            root.actionRequested(entry, identifier)
                    }
                }
            }
        }

        // Beside the app name and, on a single notification, the title.
        NotificationGroupExpandButton {
            id: expandButton
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: root.padding
            count: root.notificationCount
            expanded: root.expanded
            critical: root.criticalCard
            onClicked: root.toggleExpanded()
            onAltClicked: root.toggleExpanded()

            StyledToolTip {
                extraVisibleCondition: true
                text: root.expanded ? "Collapse"
                    : "Expand (or right-click the card)"
            }
        }
    }
}
