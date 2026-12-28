import QtQuick
import Quickshell.Hyprland
import "../shared"
import "../shared/Tokens.js" as Tokens

// Workspace indicator for one monitor (BAR-2, SHELL-3): one pill per workspace
// 1–10 showing active / occupied / empty; clicking a pill switches that
// monitor to the workspace. Data comes from Hyprland (SHELL-4).
Item {
    id: root

    property var monitor
    property var screen

    implicitWidth: strip.implicitWidth
    implicitHeight: Tokens.barHeight

    function workspaceFor(id) {
        var list = Hyprland.workspaces.values
        for (var i = 0; i < list.length; i++) {
            var w = list[i]
            if (w.id === id && root.monitor && w.monitor && w.monitor.id === root.monitor.id)
                return w
        }
        return null
    }

    function isActive(id) {
        return !!(root.monitor && root.monitor.activeWorkspace
            && root.monitor.activeWorkspace.id === id)
    }

    function isOccupied(id) {
        var w = root.workspaceFor(id)
        if (!w)
            return false
        var toplevels = w.toplevels.values
        return toplevels.length > 0
    }

    function activate(id) {
        if (root.monitor && root.monitor.name) {
            Hyprland.dispatch("focusmonitor " + root.monitor.name)
            Hyprland.dispatch("workspace " + id)
        } else {
            Hyprland.dispatch("workspace " + id)
        }
    }

    Row {
        id: strip
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapTiny

        Repeater {
            model: 10

            delegate: Item {
                id: pillItem
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: root.isActive(wsId)
                readonly property bool occupied: root.isOccupied(wsId)

                width: active ? 26 : 20
                height: 28

                Rectangle {
                    anchors.centerIn: parent
                    width: pillItem.active ? 24 : 18
                    height: 18
                    radius: Tokens.radiusFull
                    color: pillItem.active
                        ? Theme.c.colPrimary
                        : (pillItem.occupied ? Theme.c.colSecondaryContainer : "transparent")
                    border.width: pillItem.active ? 0 : 1
                    border.color: pillItem.active
                        ? Theme.c.colPrimary
                        : (pillItem.occupied ? Theme.c.colSecondaryContainer : Theme.c.colOutlineVariant)

                    Behavior on color {
                        ColorAnimation { duration: Tokens.durationEffects }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: String(pillItem.wsId)
                        color: pillItem.active
                            ? Theme.c.colOnPrimary
                            : (pillItem.occupied ? Theme.c.colOnSecondaryContainer : Theme.c.colSubtext)
                        font.family: Tokens.fontNumbers
                        font.pixelSize: Tokens.fontSizeSmallest
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    visible: pillItem.wsId === 10 && pillItem.occupied
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    width: 4
                    height: 4
                    radius: 2
                    color: Theme.c.colPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activate(pillItem.wsId)
                }
            }
        }
    }
}
