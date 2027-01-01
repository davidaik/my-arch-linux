import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Keyboard-layout indicator for the bar indicator cluster (D-170 — dots-hyprland
// HyprlandXkbIndicator): shown only when more than one layout is configured;
// displays the abbreviated layout code(s) in the indicator colour.
Loader {
    id: root

    property color color: Theme.c.colOnLayer0
    property var layoutCodes: []
    property string activeKeymap: ""
    property string layoutCode: ""
    // The lock screen always shows the layout (IDLE-4, D-180); the bar only
    // shows it while more than one layout is configured (D-170).
    property bool alwaysVisible: false
    // Text size in place of the bar one (the larger lock designs, D-336).
    property real fontSize: 0

    active: layoutCodes.length > 1 || alwaysVisible
    visible: active

    function abbreviate(fullCode) {
        return String(fullCode || "").split(":").map(function(layout) {
            var base = layout.split("-")[0]
            return base.slice(0, 4)
        }).join("\n")
    }

    function refreshLayouts() {
        if (!devicesProc.running)
            devicesProc.running = true
    }

    function findLayoutCode() {
        if (!layoutProc.running)
            layoutProc.running = true
    }

    onActiveKeymapChanged: {
        if (activeKeymap === "") {
            layoutCode = ""
            return
        }
        // Use the active keymap name as-is until base.lst resolves a code.
        layoutCode = activeKeymap
        findLayoutCode()
    }

    Process {
        id: devicesProc
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    var boards = parsed.keyboards || []
                    var mainKb = null
                    for (var i = 0; i < boards.length; i++) {
                        if (boards[i].main) {
                            mainKb = boards[i]
                            break
                        }
                    }
                    if (!mainKb) {
                        root.layoutCodes = []
                        return
                    }
                    root.layoutCodes = String(mainKb.layout || "").split(",")
                    root.activeKeymap = String(mainKb.active_keymap || "")
                } catch (e) {
                    root.layoutCodes = []
                }
            }
        }
    }

    Process {
        id: layoutProc
        command: ["cat", "/usr/share/X11/xkb/rules/base.lst"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var lines = String(this.text || "").split("\n")
                var target = root.activeKeymap
                if (target === "")
                    return
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i]
                    var t = line.trim()
                    if (t === "" || t.charAt(0) === "!")
                        continue
                    var m = line.match(/^\s*(\S+)\s+(.+)$/)
                    if (m && m[2] === target) {
                        root.layoutCode = m[1]
                        return
                    }
                    var v = line.match(/^\s*(\S+)\s+(\S+)\s+(.+)$/)
                    if (v && v[3] === target) {
                        root.layoutCode = v[2] + v[1]
                        return
                    }
                }
            }
        }
    }

    Component.onCompleted: refreshLayouts()

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event)
                return
            if (event.name === "activelayout") {
                var data = String(event.data || "")
                var idx = data.indexOf(",")
                if (idx >= 0)
                    root.activeKeymap = data.substring(idx + 1)
            } else if (event.name === "configreloaded") {
                root.refreshLayouts()
            }
        }
    }

    sourceComponent: Item {
        implicitWidth: layoutCodeText.implicitWidth
        implicitHeight: layoutCodeText.implicitHeight

        StyledText {
            id: layoutCodeText
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            text: root.abbreviate(root.layoutCode)
            color: root.color
            font.pixelSize: root.fontSize > 0 ? root.fontSize
                : Theme.fs(text.indexOf("\n") >= 0
                    ? Tokens.fontSizeSmallie : Tokens.fontSizeSmall)
            animateChange: true
        }
    }
}
