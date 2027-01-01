import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens
import "NotificationText.js" as NotificationText

// Notification item — dots-hyprland NotificationItem (D-219, D-313). `entry`
// is a NotificationEntry. Shows the summary; when `expanded` also the full
// body and the Close, action and copy buttons. Collapsed, the group around it
// handles the pointer; expanded, a click invokes this item and a swipe or
// middle click dismisses it.
Item {
    id: root

    property var entry: null
    property var view: null
    property int listIndex: -1
    property bool expanded: false
    property bool onlyNotification: false
    // Sits on a layer-3 row (date and time panel, D-308).
    property bool connected: false
    readonly property color secondaryText: connected ? Theme.c.colOnLayer1
        : Theme.c.colSubtext
    property real fontSize: Tokens.fontSizeSmall
    property real padding: root.onlyNotification ? 0 : 8

    readonly property bool isCritical: root.entry
        && root.entry.urgency === NotificationUrgency.Critical

    // The shared library stays independent of the shell singletons: callers
    // connect these to ShellState.dismissEntry / invokeEntry (D-219).
    signal dismissRequested(var entry)
    signal invokeRequested(var entry)
    signal actionRequested(var entry, string identifier)

    readonly property string body: root.entry
        ? NotificationText.styledBody(root.entry.body, root.entry.appName) : ""
    // A picture from the app (avatar, cover); theme icons are on the group.
    readonly property bool hasPicture: root.entry !== null
        && root.entry.image !== "" && !picture.isThemeIcon(root.entry.image)

    implicitHeight: background.implicitHeight

    function dismiss() {
        if (root.entry)
            root.dismissRequested(root.entry)
    }

    SwipeDismiss {
        id: swipe
        anchors.fill: parent
        enabled: root.expanded
        view: root.view
        listIndex: root.listIndex
        overshoot: picture.width + 20
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onDismissed: root.dismiss()
        onClicked: (mouse) => {
            if (moved || !root.entry)
                return
            if (mouse.button === Qt.MiddleButton)
                swipe.dismiss(false)
            // Only offers buttons: a stray click must not throw it away.
            else if (root.entry.hasDefaultAction
                    || root.entry.actions.length === 0)
                root.invokeRequested(root.entry)
        }
    }

    NotificationAppIcon {
        id: picture
        visible: root.expanded && !root.onlyNotification && root.hasPicture
        image: visible ? root.entry.image : ""
        anchors.right: background.left
        anchors.top: background.top
        anchors.rightMargin: 10
    }

    Rectangle {
        id: background
        width: parent.width
        anchors.left: parent.left
        anchors.leftMargin: swipe.offset
        radius: Tokens.radiusSmall

        Behavior on anchors.leftMargin {
            enabled: !swipe.dragging && !swipe.leaving
            NumberAnimation {
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        color: (root.expanded && !root.onlyNotification)
            ? (root.isCritical
                ? Tokens.mix(Theme.c.colSecondaryContainer,
                    Theme.c.colLayer2, 0.35)
                : (root.connected ? Theme.c.colLayer4Base : Theme.c.colLayer3))
            : Tokens.withAlpha(Theme.c.colLayer3, 0)

        implicitHeight: root.expanded
            ? contentColumn.implicitHeight + root.padding * 2
            : summaryRow.implicitHeight

        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationDefaultSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
            }
        }

        ColumnLayout {
            id: contentColumn
            anchors.fill: parent
            anchors.margins: root.expanded ? root.padding : 0
            spacing: 3

            RowLayout {
                id: summaryRow
                visible: !root.onlyNotification || !root.expanded
                Layout.fillWidth: true
                implicitHeight: summaryText.implicitHeight

                StyledText {
                    id: summaryText
                    // Short summaries leave the rest of the row to the body.
                    Layout.fillWidth: implicitWidth > root.width * 0.85
                    Layout.maximumWidth: root.width * 0.85
                    visible: !root.onlyNotification
                    font.pixelSize: Theme.fs(root.fontSize)
                    color: Theme.c.colOnLayer3
                    elide: Text.ElideRight
                    text: root.entry ? String(root.entry.summary || "") : ""
                }
                StyledText {
                    opacity: root.expanded ? 0 : 1
                    visible: opacity > 0
                    Layout.fillWidth: true
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                        }
                    }
                    font.pixelSize: Theme.fs(root.fontSize)
                    color: root.secondaryText
                    elide: Text.ElideRight
                    wrapMode: Text.Wrap
                    maximumLineCount: 1
                    textFormat: Text.StyledText
                    text: root.body.replace(/<br\/>/g, " ")
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.expanded
                opacity: root.expanded ? 1 : 0
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    visible: root.body !== ""
                    font.pixelSize: Theme.fs(root.fontSize)
                    color: root.secondaryText
                    wrapMode: Text.Wrap
                    textFormat: Text.StyledText
                    text: root.body
                    onLinkActivated: (link) => Qt.openUrlExternally(link)

                    PointingHandLinkHover {}
                }

                // Scrolls sideways when the actions do not fit.
                Flickable {
                    Layout.fillWidth: true
                    implicitHeight: actionRow.implicitHeight
                    contentWidth: Math.max(width, actionRow.implicitWidth)
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    interactive: contentWidth > width
                    clip: true

                    RowLayout {
                        id: actionRow
                        width: parent.width
                        spacing: 4

                        NotificationActionButton {
                            Layout.fillWidth: true
                            symbol: "close"
                            urgency: root.entry ? root.entry.urgency
                                : NotificationUrgency.Normal
                            onClicked: swipe.dismiss(false)
                        }
                        Repeater {
                            model: root.entry ? root.entry.actions : []
                            NotificationActionButton {
                                required property var modelData
                                Layout.fillWidth: true
                                buttonText: modelData.text
                                urgency: root.entry ? root.entry.urgency
                                    : NotificationUrgency.Normal
                                onClicked: root.actionRequested(root.entry,
                                    modelData.identifier)
                            }
                        }
                        NotificationActionButton {
                            Layout.fillWidth: true
                            urgency: root.entry ? root.entry.urgency
                                : NotificationUrgency.Normal
                            symbol: copiedTimer.running ? "inventory"
                                : "content_copy"
                            onClicked: {
                                if (!root.entry)
                                    return
                                Quickshell.clipboardText = NotificationText
                                    .plainBody(root.entry.body,
                                        root.entry.appName)
                                copiedTimer.restart()
                            }
                            Timer {
                                id: copiedTimer
                                interval: 1500
                            }
                        }
                    }
                }
            }
        }
    }
}
