import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Active window title of this monitor's active workspace (BAR-2). Uses the
// activated toplevel on that workspace, updating live from Hyprland (SHELL-4).
Item {
    id: root

    property var monitor

    readonly property string title: {
        var ws = root.monitor ? root.monitor.activeWorkspace : null
        if (!ws)
            return ""
        var list = ws.toplevels.values
        for (var i = 0; i < list.length; i++) {
            if (list[i].activated && String(list[i].title || "") !== "")
                return String(list[i].title)
        }
        for (var j = list.length - 1; j >= 0; j--) {
            if (String(list[j].title || "") !== "")
                return String(list[j].title)
        }
        return ""
    }

    visible: title !== ""
    implicitWidth: title !== "" ? Math.min(240, row.implicitWidth) : 0
    implicitHeight: Tokens.barHeight

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall

        Icon {
            name: "window"
            size: Tokens.iconSize
            color: Theme.c.colSubtext
        }

        Text {
            Layout.maximumWidth: 200
            text: root.title
            elide: Text.ElideRight
            color: Theme.c.colOnLayer0
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
