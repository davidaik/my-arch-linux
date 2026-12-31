pragma Singleton

// EasyEffects service — dots-hyprland `EasyEffects` (D-227, CC-2).
// Tracks whether easyeffects (or the Flatpak build) is installed and running
// and starts/stops its service mode.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property bool active: false

    function fetchAvailability() {
        if (!availabilityProc.running)
            availabilityProc.running = true
    }

    function fetchActiveState() {
        if (!activeProc.running)
            activeProc.running = true
    }

    function disable() {
        root.active = false
        Quickshell.execDetached(["bash", "-c",
            "pkill easyeffects || flatpak pkill com.github.wwmm.easyeffects"])
    }

    function enable() {
        root.active = true
        Quickshell.execDetached(["bash", "-c",
            "easyeffects --hide-window --service-mode "
            + "|| flatpak run com.github.wwmm.easyeffects --hide-window --service-mode"])
    }

    function toggle() {
        if (root.active)
            root.disable()
        else
            root.enable()
    }

    Process {
        id: availabilityProc
        running: true
        command: ["bash", "-c",
            "command -v easyeffects || flatpak info com.github.wwmm.easyeffects >/dev/null 2>&1"]
        onExited: (exitCode) => {
            root.available = exitCode === 0
        }
    }

    Process {
        id: activeProc
        running: true
        command: ["bash", "-c",
            "pidof easyeffects || flatpak ps | grep com.github.wwmm.easyeffects >/dev/null 2>&1"]
        onExited: (exitCode) => {
            root.active = exitCode === 0
        }
    }
}
