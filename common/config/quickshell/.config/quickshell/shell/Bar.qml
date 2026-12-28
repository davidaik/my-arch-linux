import QtQuick
import QtQuick.Layouts
import "../shared"
import "../shared/Tokens.js" as Tokens

// Bar content (BAR-1…6/11…13, SHELL-3, D-20, D-35). Left: workspace strip,
// active window title and the media module (MEDIA-4); center: clock; right
// cluster in the BAR-4 order: tray · stats · Bluetooth · Wi-Fi · audio ·
// display · battery + power profile · notification bell · control center.
Item {
    id: bar

    property var screen
    property var monitor
    property var barWindow
    property bool floating: true

    function openPanel(name, item) {
        if (!item)
            return
        var p = item.mapToItem(barContent, 0, 0)
        var offset = floating ? Tokens.barOuterGap : 0
        var sx = (screen && screen.x !== undefined ? Number(screen.x) : 0)
            + offset + p.x + item.width / 2
        ShellState.togglePanel(name, screen, sx)
    }

    Rectangle {
        id: barContent
        anchors.fill: parent
        radius: bar.floating ? Tokens.radiusFull : 0
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
        clip: true

        Item {
            anchors.fill: parent
            anchors.leftMargin: Tokens.gapMedium
            anchors.rightMargin: Tokens.gapMedium

            // --- Left: workspaces, active window, media --------------------
            Row {
                id: leftCluster
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.gapSmall

                WorkspaceStrip {
                    anchors.verticalCenter: parent.verticalCenter
                    monitor: bar.monitor
                    screen: bar.screen
                }

                ActiveWindow {
                    anchors.verticalCenter: parent.verticalCenter
                    monitor: bar.monitor
                }

                MediaBar {
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // --- Centre: clock (BAR-3) ------------------------------------
            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
            }

            // --- Right cluster in BAR-4 order ------------------------------
            Row {
                id: rightCluster
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.gapTiny

                Tray {
                    anchors.verticalCenter: parent.verticalCenter
                    barWindow: bar.barWindow
                }

                Stats {
                    anchors.verticalCenter: parent.verticalCenter
                }

                BluetoothButton {
                    id: bluetoothButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("bluetooth", bluetoothButton)
                }

                WifiButton {
                    id: wifiButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("wifi", wifiButton)
                }

                AudioButton {
                    id: audioButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("audio", audioButton)
                }

                DisplayButton {
                    id: displayButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("display", displayButton)
                }

                BatteryProfile {
                    id: batteryButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("control", batteryButton)
                }

                Bell {
                    id: bellButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("notifications", bellButton)
                }

                ControlCenterButton {
                    id: controlCenterButton
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: bar.openPanel("control", controlCenterButton)
                }
            }
        }
    }
}
