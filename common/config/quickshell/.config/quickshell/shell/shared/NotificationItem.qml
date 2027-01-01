import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens
import "NotificationText.js" as NotificationText

// Notification item — dots-hyprland NotificationItem (D-219, D-313) in Material
// 3 Expressive (D-314). `entry` is a NotificationEntry. Alone on its card it
// shows the title and two lines of body, in a collapsed group one line; when
// `expanded` the full text and the action, copy and close buttons. A popup with
// a single notification shows its actions right away. Collapsed, the group
// around it handles the pointer; expanded, a click invokes this item and a swipe
// or middle click dismisses it.
Item {
    id: root

    property var entry: null
    property var view: null
    property int listIndex: -1
    property bool expanded: false
    property bool onlyNotification: false
    property bool popup: false
    // The card around it has the critical colours.
    property bool criticalCard: false
    // Room for the expand button beside the title.
    property real titleInset: 0
    property real fontSize: Tokens.fontSizeSmall

    // One line in a collapsed group; a card of its own in an expanded one.
    readonly property bool compact: !expanded && !onlyNotification
    readonly property bool ownCard: expanded && !onlyNotification
    readonly property real padding: ownCard ? 8 : 0
    readonly property bool errorSurface: criticalCard || (ownCard && isCritical)
    readonly property color titleColor: errorSurface ? Theme.c.colOnErrorContainer
        : (isCritical ? Theme.c.colError : Theme.c.colOnLayer3)
    readonly property color bodyColor: errorSurface ? Theme.c.colOnErrorContainer
        : Theme.c.colOnLayer1

    readonly property bool isCritical: root.entry !== null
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

        color: !root.ownCard ? Tokens.withAlpha(Theme.c.colLayer4Base, 0)
            : (root.isCritical
                ? (root.criticalCard ? Theme.c.colErrorContainerHover
                    : Theme.c.colErrorContainer)
                : Theme.c.colLayer4Base)

        // Not animated: the group's height is, and reveals this one (D-314).
        implicitHeight: contentColumn.implicitHeight + root.padding * 2

        ColumnLayout {
            id: contentColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.padding
            spacing: 2

            RowLayout {
                visible: root.compact
                Layout.fillWidth: true

                StyledText {
                    // Short summaries leave the rest of the row to the body.
                    Layout.fillWidth: implicitWidth > root.width * 0.85
                    Layout.maximumWidth: root.width * 0.85
                    font.pixelSize: Theme.fs(root.fontSize)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightMedium)
                    color: root.titleColor
                    elide: Text.ElideRight
                    text: root.entry ? root.entry.summary : ""
                }
                StyledText {
                    Layout.fillWidth: true
                    font.pixelSize: Theme.fs(root.fontSize)
                    color: root.bodyColor
                    elide: Text.ElideRight
                    wrapMode: Text.Wrap
                    maximumLineCount: 1
                    textFormat: Text.StyledText
                    text: root.body.replace(/<br\/>/g, " ")
                }
            }

            StyledText {
                Layout.fillWidth: true
                Layout.rightMargin: root.titleInset
                visible: !root.compact && text !== ""
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                color: root.titleColor
                elide: Text.ElideRight
                wrapMode: root.expanded ? Text.Wrap : Text.NoWrap
                text: root.entry ? root.entry.summary : ""
            }

            StyledText {
                Layout.fillWidth: true
                visible: !root.compact && root.body !== ""
                font.pixelSize: Theme.fs(root.fontSize)
                color: root.bodyColor
                linkColor: root.errorSurface ? root.bodyColor : Theme.c.colPrimary
                wrapMode: Text.Wrap
                elide: root.expanded ? Text.ElideNone : Text.ElideRight
                maximumLineCount: root.expanded ? 1000
                    : Tokens.notificationBodyLines
                textFormat: Text.StyledText
                text: root.body
                onLinkActivated: (link) => Qt.openUrlExternally(link)

                PointingHandLinkHover {}
            }

            // Scrolls sideways when the actions do not fit.
            Flickable {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.notificationActionGap
                visible: root.expanded || (root.popup && root.onlyNotification
                    && actionRow.actions.length > 0)
                implicitHeight: actionRow.implicitHeight
                contentWidth: Math.max(width, actionRow.implicitWidth)
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth > width
                clip: true

                RowLayout {
                    id: actionRow
                    readonly property var actions: root.entry
                        ? root.entry.actions : []
                    width: parent.width
                    spacing: Tokens.controlConnectedGap

                    // Without actions, copy and close sit at the right end.
                    Item {
                        visible: actionRow.actions.length === 0
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: actionRow.actions
                        NotificationActionButton {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            buttonText: modelData.text
                            primary: index === 0
                            critical: root.errorSurface
                            first: index === 0
                            last: !root.expanded
                                && index === actionRow.actions.length - 1
                            onClicked: root.actionRequested(root.entry,
                                modelData.identifier)
                        }
                    }
                    NotificationActionButton {
                        visible: root.expanded
                        first: actionRow.actions.length === 0
                        critical: root.errorSurface
                        symbol: copiedTimer.running ? "inventory"
                            : "content_copy"
                        onClicked: {
                            if (!root.entry)
                                return
                            Quickshell.clipboardText = NotificationText
                                .plainBody(root.entry.body, root.entry.appName)
                            copiedTimer.restart()
                        }
                        Timer {
                            id: copiedTimer
                            interval: 1500
                        }
                        StyledToolTip {
                            extraVisibleCondition: true
                            text: copiedTimer.running ? "Copied" : "Copy text"
                        }
                    }
                    NotificationActionButton {
                        visible: root.expanded
                        last: true
                        critical: root.errorSurface
                        symbol: "close"
                        onClicked: swipe.dismiss(false)
                        StyledToolTip {
                            extraVisibleCondition: true
                            text: "Dismiss"
                        }
                    }
                }
            }
        }
    }
}
