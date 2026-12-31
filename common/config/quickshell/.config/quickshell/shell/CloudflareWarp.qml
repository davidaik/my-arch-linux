pragma Singleton

// Cloudflare WARP service — dots-hyprland `CloudflareWarpToggle` (D-227,
// CC-2, D-233). Uses `warp-cli status` / `connect` / `disconnect`; a missing
// registration is created automatically like dots.
//
// D-233: `available` is whether `warp-cli` is installed, never whether the
// status probe printed anything. With warp-svc.service stopped, `warp-cli
// status` wrote "Unable to connect to the CloudflareWARP daemon: No such
// file or directory" to stderr (stdout empty, exit 1), so the old
// `text.length > 0` probe left `available` false and the toggle greyed out
// and unclickable. The status probe now merges stderr (2>&1), tells a
// stopped daemon apart from a missing registration, and re-polls every 5 s
// (plus when the control center opens), so starting warp-svc.service enables
// the toggle without a shell restart.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool installed: false
    property bool daemonDown: false
    property bool connected: false

    // Clickable as soon as warp-cli exists; a click while the daemon is down
    // still notifies the user with the command that fixes it.
    readonly property bool available: root.installed

    function fetchAvailability() {
        if (!availabilityProc.running)
            availabilityProc.running = true
    }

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

    function notify(body) {
        Quickshell.execDetached(["notify-send", "Cloudflare WARP", body,
            "-a", "Shell"])
    }

    // warp-cli presence (D-233): the binary is what the toggle drives.
    Process {
        id: availabilityProc
        running: true
        command: ["bash", "-c", "command -v warp-cli >/dev/null 2>&1"]
        onExited: (exitCode) => {
            root.installed = exitCode === 0
            if (root.installed)
                root.fetchStatus()
        }
    }

    Process {
        id: statusProc
        command: ["bash", "-c", "warp-cli status 2>&1"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const text = String(this.text || "")
                if (text.length === 0)
                    return
                // Daemon not running: "Unable to connect to the
                // CloudflareWARP daemon: No such file or directory".
                root.daemonDown = text.indexOf("Unable to connect") >= 0
                if (root.daemonDown) {
                    root.connected = false
                    return
                }
                // No registration yet: "Registration Missing due to: …"
                // (older releases: "Unable to find existing registration").
                if (text.indexOf("Registration Missing") >= 0
                    || text.indexOf("Unable to find existing registration") >= 0) {
                    if (!registerProc.running)
                        registerProc.running = true
                    return
                }
                if (text.indexOf("Disconnected") >= 0)
                    root.connected = false
                else if (text.indexOf("Connected") >= 0)
                    root.connected = true
            }
        }
    }

    // D-233: keep the status current — the daemon may be started (or the
    // registration finished) while the shell runs.
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            if (root.installed)
                root.fetchStatus()
            else
                root.fetchAvailability()
        }
    }

    Process {
        id: registerProc
        command: ["bash", "-c", "warp-cli registration new"]
        onExited: (exitCode) => {
            if (exitCode === 0)
                root.connect()
            else
                root.notify("Registration failed. Please inspect manually with the warp-cli command")
        }
    }

    Process {
        id: connectProc
        command: ["bash", "-c", "warp-cli connect"]
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.connected = false
                if (root.daemonDown)
                    root.notify("The WARP daemon (warp-svc.service) is not running — "
                        + "start it with: sudo systemctl enable --now warp-svc.service")
                else
                    root.notify("Connection failed. Please inspect manually with the warp-cli command")
            }
        }
    }
}
