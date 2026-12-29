import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Notification history panel (NOTIF-3, BAR-12, SHELL-2): newest-first list of
// received notifications with app, summary, body and time; individual dismiss
// and clear-all; opened/toggled from the bar bell (or Super+N); closes on Esc,
// by clicking outside or by clicking the bell again — never steals keyboard
// focus (WlrKeyboardFocus.None + click-outside scrim; Esc via the global
// shortcut — D-123). Do Not Disturb toggle state
// lives here and in the control center (NOTIF-4; full CC toggle in Phase 7).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.panel === "notifications"

    screen: ShellState.panelScreen || ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notification-history"

    readonly property real panelWidth: Math.min(Tokens.popupWidth, width - Tokens.gapHuge * 2)
    readonly property real panelX: {
        var sw = width
        var ax = ShellState.panelAnchorX
        if (ax === undefined || ax < 0)
            return sw - panelWidth - Tokens.gapMedium
        return Math.max(Tokens.gapMedium, Math.min(sw - panelWidth - Tokens.gapMedium, ax - panelWidth + 28))
    }
    readonly property real panelY: {
        if (ShellState.barFloating)
            return Tokens.barTotalHeight + Tokens.gapSmall
        return Tokens.barHeight + Tokens.gapSmall
    }

    onIsOpenChanged: {
        if (isOpen)
            ShellState.unread = 0
    }

    // Click-outside layer. Panels never take keyboard focus (WlrKeyboardFocus.None,
    // no focus grab); Esc closes any open surface through the non-consuming
    // Hyprland Escape bind + quickshell's GlobalShortcut (SHELL-2, D-123).
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Rectangle {
        id: panel
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: Math.min(480, root.height - y - Tokens.gapHuge)
        radius: Tokens.radiusNormal
        color: Theme.c.colLayer1
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer1Border

        // swallow clicks inside the panel
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: ShellState.dnd ? "notifications_off" : "notifications"
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer1
                }

                Text {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                ShellButton {
                    compact: true
                    icon: "delete_sweep"
                    text: "Clear all"
                    enabled: ShellState.history.length > 0
                    onClicked: ShellState.clearHistory()
                }
            }

            // Do Not Disturb state (NOTIF-4); the control center toggle is
            // wired in Phase 7 to the same ShellState.dnd.
            Switch {
                Layout.fillWidth: true
                text: "Do Not Disturb"
                checked: ShellState.dnd
                onToggled: (value) => ShellState.setDnd(value)
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.c.colOutlineVariant
            }

            ListView {
                id: historyList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                model: ShellState.history

                delegate: Rectangle {
                    id: entryRow
                    required property var modelData
                    required property int index

                    width: historyList.width
                    height: entryContent.implicitHeight + Tokens.gapMedium * 2
                    radius: Tokens.radiusSmall
                    color: entryMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent"

                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton)
                                ShellState.dismissEntry(entryRow.modelData)
                            else
                                ShellState.invokeEntry(entryRow.modelData)
                        }
                    }

                    RowLayout {
                        id: entryContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.rightMargin: Tokens.gapSmall
                        spacing: Tokens.gapMedium

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Layout.alignment: Qt.AlignTop
                            radius: Tokens.radiusVerySmall
                            color: Theme.c.colLayer2

                            Image {
                                id: historyIcon
                                anchors.fill: parent
                                anchors.margins: 5
                                source: entryRow.modelData.appIcon
                                    ? Quickshell.iconPath(entryRow.modelData.appIcon, true) : ""
                                visible: source !== ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: !historyIcon.visible
                                name: "notifications"
                                size: Tokens.iconSize
                                color: Theme.c.colSubtext
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.gapTiny

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.gapSmall

                                Text {
                                    Layout.fillWidth: true
                                    text: entryRow.modelData.appName !== ""
                                        ? entryRow.modelData.appName : "Notification"
                                    elide: Text.ElideRight
                                    color: Theme.c.colSubtext
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                    font.weight: Tokens.weightTitle
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    text: Qt.formatTime(entryRow.modelData.time, "HH:mm")
                                    color: Theme.c.colSubtext
                                    font.family: Tokens.fontNumbers
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                    textFormat: Text.PlainText
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: entryRow.modelData.summary
                                elide: Text.ElideRight
                                color: Theme.c.colOnLayer1
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                font.weight: Tokens.weightTitle
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: entryRow.modelData.body !== ""
                                text: entryRow.modelData.body
                                maximumLineCount: 3
                                wrapMode: Text.Wrap
                                elide: Text.ElideRight
                                color: Theme.c.colSubtext
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                font.weight: Tokens.weightBody
                                textFormat: Text.PlainText
                            }
                        }

                        // Individual dismiss (touch target 44 px)
                        Item {
                            Layout.preferredWidth: Tokens.touchTarget
                            Layout.preferredHeight: Tokens.touchTarget
                            Layout.alignment: Qt.AlignTop

                            Rectangle {
                                anchors.centerIn: parent
                                width: 32
                                height: 32
                                radius: Tokens.radiusFull
                                color: dismissMouse.containsMouse ? Theme.c.colLayer2Hover : "transparent"

                                Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Tokens.iconSize
                                    color: Theme.c.colSubtext
                                }
                            }

                            MouseArea {
                                id: dismissMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.dismissEntry(entryRow.modelData)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: ShellState.history.length === 0
                spacing: Tokens.gapSmall

                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "notifications_none"
                    size: 32
                    color: Theme.c.colSubtext
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No notifications"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
