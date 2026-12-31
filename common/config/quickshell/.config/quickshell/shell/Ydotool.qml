pragma Singleton

// Ydotool service — dots-hyprland `Ydotool` (D-227, CC-2): sends virtual key
// events for the on-screen keyboard. Keycodes are Linux input event codes.
import QtQuick
import Quickshell

Singleton {
    id: root

    // 0 off, 1 on, 2 caps lock
    property int shiftMode: 0
    property var shiftKeys: [42, 54]
    property var altKeys: [56, 100]
    property var ctrlKeys: [29, 97]

    function releaseAllKeys() {
        const keycodes = []
        for (let i = 0; i < 249; i++)
            keycodes.push(i + ":0")
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"]
            .concat(keycodes))
        root.shiftMode = 0
    }

    function releaseShiftKeys() {
        const args = []
        for (let i = 0; i < root.shiftKeys.length; i++)
            args.push(root.shiftKeys[i] + ":0")
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"].concat(args))
        root.shiftMode = 0
    }

    function press(keycode) {
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0",
            String(keycode) + ":1"])
    }

    function release(keycode) {
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0",
            String(keycode) + ":0"])
    }
}
