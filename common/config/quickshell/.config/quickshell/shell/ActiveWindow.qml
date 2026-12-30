import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Active window of this monitor's active workspace (BAR-2, D-170 — dots-hyprland
// ActiveWindow): two lines — app id in 12 px colSubtext and the window title in
// 15 px colOnLayer0, column spacing -4, both elided on the right.
Item {
    id: root

    property var monitor

    readonly property var workspace: root.monitor ? root.monitor.activeWorkspace : null
    readonly property var activeToplevel: {
        var ws = root.workspace
        if (!ws || !ws.toplevels)
            return null
        var list = ws.toplevels.values
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].activated)
                return list[i]
        }
        return list.length > 0 ? list[list.length - 1] : null
    }
    readonly property string appId: {
        var win = root.activeToplevel
        if (!win)
            return "Desktop"
        var id = win.wayland ? String(win.wayland.appId || "") : ""
        if (id === "")
            id = String(win.appId || "")
        return id !== "" ? id : "Desktop"
    }
    readonly property string title: {
        var win = root.activeToplevel
        if (win && String(win.title || "") !== "")
            return String(win.title)
        var id = root.workspace ? Number(root.workspace.id) : 1
        return "Workspace " + id
    }

    implicitWidth: colLayout.implicitWidth
    implicitHeight: Tokens.barHeight

    ColumnLayout {
        id: colLayout
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
            right: parent.right
        }
        spacing: -Tokens.gapSmall

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.appId
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barActiveWindowAppSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.title
            color: Theme.c.colOnLayer0
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barActiveWindowTitleSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
