pragma Singleton

// Cloudflare WARP service — dots-hyprland `CloudflareWarpToggle` (D-227,
// CC-2). Uses `warp-cli status` / `connect` / `disconnect`; a missing
// registration is created automatically like dots.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property bool connected: false

    function fetchStatus() {
        if (!statusProc.running)
            statusProc.running = true
    }

    function connect() {
        root.connected = true
        if (!connectProc.running)
            connectProc.running = true
    }

    function disconnect() {
        root.connected = false
        Quickshell.execDetached(["warp-cli", "disconnect"])
    }

    function toggle() {
        if (root.connected)
            root.disconnect()
        else
            root.connect()
    }

    Process {
        id: statusProc
        running: true
        command: ["bash", "-c", "warp-cli status"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const text = String(this.text || "")
                if (text.length > 0)
                    root.available = true
                if (text.indexOf("Unable") >= 0) {
                    if (!registerProc.running)
                        registerProc.running = true
                } else if (text.indexOf("Connected") >= 0) {
                    root.connected = true
                } else if (text.indexOf("Disconnected") >= 0) {
                    root.connected = false
                }
            }
        }
    }

    Process {
        id: registerProc
        command: ["bash", "-c", "warp-cli registration new"]
        onExited: (exitCode) => {
            if (exitCode === 0)
                root.connect()
            else
                Quickshell.execDetached(["notify-send", "Cloudflare WARP",
                    "Registration failed. Please inspect manually with the warp-cli command",
                    "-a", "Shell"])
        }
    }

    Process {
        id: connectProc
        command: ["bash", "-c", "warp-cli connect"]
        onExited: (exitCode) => {
            if (exitCode !== 0)
                Quickshell.execDetached(["notify-send", "Cloudflare WARP",
                    "Connection failed. Please inspect manually with the warp-cli command",
                    "-a", "Shell"])
        }
    }
}
