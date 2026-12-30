import QtQuick
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Network indicator for the bar indicator cluster (BAR-7, D-170 — dots-hyprland
// Network.materialSymbol): reflects radio state, connection and signal strength
// from NetworkManager (polled every 5 s). Ethernet shows "lan"; a connected
// Wi-Fi shows the signal-strength bars; radio off -> signal_wifi_off.
Item {
    id: root

    property color color: Theme.c.colOnLayer0
    property string wifiState: "unknown"
    property string radio: "unknown"
    property int signalStrength: -1
    property bool ethernet: false

    readonly property string iconName: {
        if (ethernet)
            return "lan"
        if (radio === "disabled" || wifiState === "unavailable")
            return "signal_wifi_off"
        if (wifiState.indexOf("connected") === 0) {
            if (signalStrength > 83)
                return "signal_wifi_4_bar"
            if (signalStrength > 67)
                return "network_wifi"
            if (signalStrength > 50)
                return "network_wifi_3_bar"
            if (signalStrength > 33)
                return "network_wifi_2_bar"
            if (signalStrength > 17)
                return "network_wifi_1_bar"
            return "signal_wifi_0_bar"
        }
        if (wifiState.indexOf("connecting") === 0)
            return "signal_wifi_statusbar_not_connected"
        if (wifiState === "disconnected" || wifiState === "unknown")
            return "wifi_find"
        return "signal_wifi_bad"
    }

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    function refresh() {
        if (!nmProc.running)
            nmProc.running = true
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: nmProc
        command: ["sh", "-c", "dev=$(nmcli -t -f TYPE,STATE device 2>/dev/null); w=$(printf '%s\\n' \"$dev\" | awk -F: '$1==\"wifi\"{print $2; exit}'); e=$(printf '%s\\n' \"$dev\" | awk -F: '$1==\"ethernet\" && $2 ~ /^connected/{print \"yes\"; exit}'); r=$(nmcli radio wifi 2>/dev/null); s=$(nmcli -t -f IN-USE,SIGNAL dev wifi 2>/dev/null | awk -F: '$1==\"*\"{print $2; exit}'); printf '%s|%s|%s|%s\\n' \"$w\" \"$r\" \"$s\" \"$e\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var parts = String(this.text || "").trim().split("|")
                if (parts.length >= 4) {
                    root.wifiState = parts[0] || "unknown"
                    root.radio = parts[1] || "unknown"
                    root.signalStrength = parseInt(parts[2], 10) || -1
                    root.ethernet = parts[3] === "yes"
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
