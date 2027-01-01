import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens

// Group of notifications from one app — dots-hyprland NotificationGroup
// (D-219), adapted to our ShellState entry model. `entries` is a list of our
// history entries for `appName`; right-click or the chevron expands, middle
// click or drag dismisses the group, clicking a single-notification group
// invokes it.
MouseArea {
    id: root

    property var entries: []
    property string appName: ""
    property string appIcon: ""
    property var time: null
    property bool expanded: false
    property bool popup: false
    property real padding: 10
    // Part of a joined list (date and time panel, D-308): 16 px corners at the ends
    // of the list, 4 px between rows, layer 3, cookie-shaped app icon.
    property bool connected: false
    property bool firstRow: true
    property bool lastRow: true
    readonly property color secondaryText: connected ? Theme.c.colOnLayer1
        : Theme.c.colSubtext

    readonly property int notificationCount: entries ? entries.length : 0
    readonly property bool multipleNotifications: notificationCount > 1
    readonly property bool isCritical: {
        for (var i = 0; i < notificationCount; i++) {
            if (entries[i].urgency === NotificationUrgency.Critical)
                return true
        }
        return false
    }

    // Signals decouple the shared widget from the shell singletons (D-219).
    signal dismissRequested(var entry)
    signal invokeRequested(var entry)

    implicitHeight: background.implicitHeight
    hoverEnabled: true

    function toggleExpanded() {
        root.expanded = !root.expanded
    }
    function dismissAll() {
        for (var i = 0; i < notificationCount; i++)
            root.dismissRequested(entries[i])
    }

    DragManager {
        id: dragManager
        anchors.fill: parent
        interactive: !root.expanded
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onPressed: {
            if (mouse.button === Qt.RightButton)
                root.toggleExpanded()
        }
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) {
                root.dismissAll()
                return
            }
            if (mouse.button === Qt.LeftButton
                && root.notificationCount === 1)
                root.invokeRequested(root.entries[0])
        }
        onDragReleased: (diffX, diffY) => {
            if (Math.abs(diffX) > 70)
                root.dismissAll()
            else
                dragManager.resetDrag()
        }
    }

    Rectangle {
        id: background
        anchors.left: parent.left
        width: parent.width
        color: root.popup ? Theme.c.colBackgroundSurfaceContainer
            : (root.connected ? Theme.c.colLayer3Base : Theme.c.colLayer2)
        topLeftRadius: !root.connected ? Tokens.radiusNormal
            : (root.firstRow ? Tokens.controlNotificationOuterRadius
                : Tokens.controlNotificationInnerRadius)
        topRightRadius: topLeftRadius
        bottomLeftRadius: !root.connected ? Tokens.radiusNormal
            : (root.lastRow ? Tokens.controlNotificationOuterRadius
                : Tokens.controlNotificationInnerRadius)
        bottomRightRadius: bottomLeftRadius
        clip: true
        implicitHeight: root.expanded
            ? row.implicitHeight + root.padding * 2
            : Math.min(80, row.implicitHeight + root.padding * 2)

        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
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
                normalShape: root.connected
                    ? MaterialShape.Shape.Cookie9Sided
                    : MaterialShape.Shape.Circle
                appIcon: root.appIcon
                summary: root.entries && root.entries.length > 0
                    ? String(root.entries[0].summary || "") : ""
                urgency: root.isCritical ? NotificationUrgency.Critical
                    : NotificationUrgency.Normal
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.expanded ? (root.multipleNotifications ? 5 : 0) : 0

                Item {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(topTextRow.implicitHeight,
                        expandButton.implicitHeight)

                    RowLayout {
                        id: topTextRow
                        anchors.left: parent.left
                        anchors.right: expandButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.multipleNotifications
                                ? String(root.appName || "Notification")
                                : (root.entries && root.entries.length > 0
                                    ? String(root.entries[0].summary || "") : "")
                            font.pixelSize: Theme.fs(root.multipleNotifications
                                ? Tokens.fontSizeSmaller : Tokens.fontSizeSmall)
                            font.variableAxes: root.connected
                                ? Tokens.roundedAxes(Tokens.weightEmphasized)
                                : ({ "wght": Tokens.weightBody, "wdth": 100 })
                            color: root.multipleNotifications
                                ? root.secondaryText : Theme.c.colOnLayer2
                        }
                        StyledText {
                            Layout.rightMargin: 10
                            text: root.time ? Qt.formatTime(root.time, "HH:mm")
                                : ""
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                            color: root.secondaryText
                        }
                    }

                    NotificationGroupExpandButton {
                        id: expandButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        count: root.notificationCount
                        expanded: root.expanded
                        onClicked: root.toggleExpanded()
                        altAction: () => root.toggleExpanded()
                        visible: root.multipleNotifications
                    }
                }

                StyledListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: contentHeight
                    implicitHeight: contentHeight
                    interactive: false
                    spacing: root.expanded ? 5 : 3
                    model: root.expanded
                        ? (root.entries || []) : (root.entries || []).slice(0, 2)
                    delegate: NotificationItem {
                        required property int index
                        required property var modelData
                        width: ListView.view ? ListView.view.width : 0
                        entry: modelData
                        expanded: root.expanded
                        connected: root.connected
                        onlyNotification: root.notificationCount === 1
                        opacity: (!root.expanded && index === 1
                            && root.notificationCount > 2) ? 0.5 : 1
                        visible: root.expanded || index < 2
                        onDismissRequested: (entry) =>
                            root.dismissRequested(entry)
                        onInvokeRequested: (entry) =>
                            root.invokeRequested(entry)
                    }
                }
            }
        }
    }
}
