pragma Singleton

// Game mode service — dots-hyprland `GameModeToggle` (D-227, CC-2).
//
// Game mode disables Hyprland animations, shadows, blur, gaps and window
// rounding and allows tearing, using runtime `hl.config` changes (the config
// is Lua, D-95). Turning it off restores the repo's modules/decoration.lua and
// modules/animations.lua values: animations/shadow/blur enabled, gaps 4/5,
// border 1, rounding 18, tearing off.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool enabled: false
    property bool stateKnown: false

    function refresh() {
        if (!getProc.running)
            getProc.running = true
    }

    function apply(configLua) {
        Quickshell.execDetached(["hyprctl", "eval", "hl.config(" + configLua + ")"])
    }

    function enable() {
        root.enabled = true
        root.apply("{ animations = { enabled = false }, "
            + "decoration = { shadow = { enabled = false }, "
            + "blur = { enabled = false }, rounding = 0 }, "
            + "general = { gaps_in = 0, gaps_out = 0, border_size = 1, "
            + "allow_tearing = true } }")
    }

    function disable() {
        root.enabled = false
        root.apply("{ animations = { enabled = true }, "
            + "decoration = { shadow = { enabled = true }, "
            + "blur = { enabled = true }, rounding = 18 }, "
            + "general = { gaps_in = 4, gaps_out = 5, border_size = 1, "
            + "allow_tearing = false } }")
    }

    function toggle() {
        if (root.enabled)
            root.disable()
        else
            root.enable()
    }

    Process {
        id: getProc
        // dots GameModeToggle: toggled = !animations:enabled
        command: ["hyprctl", "getoption", "animations:enabled"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = String(this.text || "")
                root.stateKnown = true
                root.enabled = text.indexOf("true") < 0
            }
        }
    }

    Component.onCompleted: refresh()
}
