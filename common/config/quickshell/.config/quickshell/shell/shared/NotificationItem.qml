import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens

// Notification item — dots-hyprland NotificationItem (D-219), adapted to our
// ShellState entry objects (`entry`: appName, appIcon, summary, body, urgency,
// time, hasActions). Shows the summary; when `expanded` also the body and the
// Close / copy action buttons. Clicking invokes the default action (our
// ShellState.invokeEntry), the Close button dismisses.
Item {
    id: root

    property var entry: null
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

    implicitHeight: background.implicitHeight

    function dismiss() {
        if (root.entry)
            root.dismissRequested(root.entry)
    }
    function invoke() {
        if (root.entry)
            root.invokeRequested(root.entry)
    }

    Rectangle {
        id: background
        width: parent.width
        anchors.left: parent.left
        radius: Tokens.radiusSmall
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

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton)
                    root.dismiss()
                else
                    root.invoke()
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
                    Layout.fillWidth: true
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
                    text: root.entry ? String(root.entry.body || "") : ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.expanded
                opacity: root.expanded ? 1 : 0
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    visible: root.entry && String(root.entry.body || "") !== ""
                    font.pixelSize: Theme.fs(root.fontSize)
                    color: root.secondaryText
                    wrapMode: Text.Wrap
                    text: root.entry ? String(root.entry.body || "") : ""
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    NotificationActionButton {
                        Layout.fillWidth: true
                        buttonText: "Close"
                        urgency: root.entry ? root.entry.urgency
                            : NotificationUrgency.Normal
                        onClicked: root.dismiss()
                    }
                    NotificationActionButton {
                        Layout.fillWidth: true
                        urgency: root.entry ? root.entry.urgency
                            : NotificationUrgency.Normal
                        onClicked: {
                            if (root.entry)
                                Quickshell.clipboardText = String(root.entry.body || "")
                        }
                        contentItem: MaterialSymbol {
                            iconSize: Tokens.fontSizeLarger
                            color: root.isCritical ? Theme.c.m3onSurfaceVariant
                                : Theme.c.m3onSurface
                            text: "content_copy"
                        }
                    }
                }
            }
        }
    }
}
