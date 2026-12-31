pragma Singleton

// Ydotool service — dots-hyprland `Ydotool` (D-227, CC-2): sends virtual key
// events for the on-screen keyboard. Keycodes are Linux input event codes.
//
// The keys only reach the focused window when the ydotool package is
// installed and its ydotoold daemon is running (control-center.sh installs
// ydotool and enables the user service — D-228). When it is missing, pressing
// a key reports it once through notify-send instead of silently doing
// nothing.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // 0 off, 1 on, 2 caps lock
    property int shiftMode: 0
    property var shiftKeys: [42, 54]
    property var altKeys: [56, 100]
    property var ctrlKeys: [29, 97]

    // ydotool presence (checked at startup and when the OSK opens, D-228).
    property bool available: true
    property bool checked: false
    property bool warned: false

    function refresh() {
        if (!checkProc.running)
            checkProc.running = true
    }

    function warnUnavailable() {
        if (root.warned)
            return
        root.warned = true
        Quickshell.execDetached(["notify-send", "On-screen keyboard",
            "ydotool is not installed or its daemon is not running — "
            + "run common/scripts/control-center.sh (D-228)", "-a", "Shell"])
    }

    // Probe that the ydotool binary exists (it is what sends the key events;
    // without it the OSK cannot type anything — D-228). The daemon check is
    // left to the notification text: ydotool also works daemon-less when
    // /dev/uinput is writable.
    Process {
        id: checkProc
        running: true
        command: ["bash", "-c", "command -v ydotool >/dev/null 2>&1"]
        onExited: (exitCode) => {
            root.checked = true
            root.available = exitCode === 0
            if (!root.available)
                root.warnUnavailable()
        }
    }

    Component.onCompleted: refresh()

    function releaseAllKeys() {
        if (!root.available)
            return
        const keycodes = []
        for (let i = 0; i < 249; i++)
            keycodes.push(i + ":0")
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"]
            .concat(keycodes))
        root.shiftMode = 0
    }

    function releaseShiftKeys() {
        if (!root.available)
            return
        const args = []
        for (let i = 0; i < root.shiftKeys.length; i++)
            args.push(root.shiftKeys[i] + ":0")
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"].concat(args))
        root.shiftMode = 0
    }

    function press(keycode) {
        if (!root.available) {
            root.refresh()
            root.warnUnavailable()
            return
        }
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0",
            String(keycode) + ":1"])
    }

    function release(keycode) {
        if (!root.available)
            return
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0",
            String(keycode) + ":0"])
    }
}
