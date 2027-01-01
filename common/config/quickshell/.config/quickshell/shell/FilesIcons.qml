pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Icon-theme lookup of the "System icons" style (FILES-54, D-301). Names
// resolve through Quickshell.iconPath, except icons Qt's SVG renderer draws
// with a black box: files-icons.py renders those once with librsvg. The helper
// runs only when the style is in use; `ready` keeps items blank until then.
Singleton {
    id: root

    readonly property bool enabled: ShellSettings.filesIconStyle === "system"
    property bool ready: false
    property var repaired: ({})

    // Source of the first name the theme has, "" when it has none.
    function resolve(names) {
        for (var i = 0; i < names.length; i++) {
            if (repaired[names[i]])
                return "file://" + String(repaired[names[i]]).split("/").map(encodeURIComponent).join("/")
            var source = Quickshell.iconPath(names[i], true)
            if (source !== "")
                return source
        }
        return ""
    }

    Process {
        running: root.enabled && !root.ready
        command: ["python3", String(Quickshell.env("HOME") || "")
            + "/.config/quickshell/shell/scripts/files-icons.py"]
        stdout: StdioCollector { id: output }
        onExited: {
            try {
                root.repaired = JSON.parse(String(output.text || "{}"))
            } catch (e) {
                root.repaired = {}
            }
            root.ready = true
        }
    }
}
