import QtQuick
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Bluetooth indicator for the bar indicator cluster (BAR-10, D-170 — dots-hyprland
// BluetoothStatus): bluetooth_connected when a device is connected, bluetooth
// when the adapter is powered, bluetooth_disabled otherwise (polled every 5 s).
Item {
    id: root

    property color color: Theme.c.colOnLayer0
    property bool powered: false
    property int connectedCount: 0

    readonly property string iconName: !powered ? "bluetooth_disabled"
        : (connectedCount > 0 ? "bluetooth_connected" : "bluetooth")

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    function refresh() {
        if (!btProc.running)
            btProc.running = true
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: btProc
        command: ["sh", "-c", "p=$(bluetoothctl show 2>/dev/null | sed -n 's/^[[:space:]]*Powered: //p' | head -n1); c=$(bluetoothctl devices Connected 2>/dev/null | grep -c Device); printf '%s|%s\\n' \"$p\" \"$c\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var parts = String(this.text || "").trim().split("|")
                if (parts.length >= 2) {
                    root.powered = (parts[0] || "").toLowerCase() === "yes"
                    root.connectedCount = parseInt(parts[1], 10) || 0
                }
            }
        }
    }

    Icon {
        id: icon
        name: root.iconName
        size: Tokens.barIndicatorIconSize
        color: root.color
    }
}
