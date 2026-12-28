import QtQuick
import Quickshell.Io
import "../shared"
import "../shared/Tokens.js" as Tokens

// Wi-Fi button (BAR-7, part of BAR-4 right cluster): icon reflects radio state
// and connection from NetworkManager (live poll every 5 s; the full menu lands
// in Phase 7). Click opens the Wi-Fi menu hook.
ShellButton {
    id: root

    property string wifiState: "unknown"
    property string radio: "unknown"
    property int signalStrength: -1

    compact: true
    iconSize: Tokens.iconSize
    text: ""
    icon: {
        if (radio === "disabled" || wifiState === "unavailable")
            return "wifi_off"
        if (wifiState.indexOf("connected") === 0)
            return "wifi"
        return "wifi_find"
    }

    function refresh() {
        if (!wifiProc.running)
            wifiProc.running = true
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: wifiProc
        command: ["sh", "-c", "state=$(nmcli -t -f TYPE,STATE device 2>/dev/null | awk -F: '$1==\"wifi\"{print $2; exit}'); radio=$(nmcli radio wifi 2>/dev/null); sig=$(nmcli -t -f IN-USE,SIGNAL dev wifi 2>/dev/null | awk -F: '$1==\"*\"{print $2; exit}'); printf '%s|%s|%s\\n' \"$state\" \"$radio\" \"$sig\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var parts = String(this.text || "").trim().split("|")
                if (parts.length >= 3) {
                    root.wifiState = parts[0] || "unknown"
                    root.radio = parts[1] || "unknown"
                    root.signalStrength = parseInt(parts[2], 10) || -1
                }
            }
        }
    }
}
