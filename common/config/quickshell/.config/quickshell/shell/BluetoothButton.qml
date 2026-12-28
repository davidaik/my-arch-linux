import QtQuick
import Quickshell.Io
import "../shared"
import "../shared/Tokens.js" as Tokens

// Bluetooth button (BAR-10, BAR-4 right cluster): reflects adapter power and
// connected devices from BlueZ (live poll every 5 s; the menu lands in Phase 7).
ShellButton {
    id: root

    property bool powered: false
    property int connectedCount: 0

    compact: true
    iconSize: Tokens.iconSize
    text: ""
    icon: !powered ? "bluetooth_disabled"
        : (connectedCount > 0 ? "bluetooth_connected" : "bluetooth")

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
}
