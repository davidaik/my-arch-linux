import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import "shared"
import "shared/Tokens.js" as Tokens

// Tray overflow grid (BAR-5, SETTINGS-2, D-197 — dots SysTray overflow popup):
// the unpinned StatusNotifierItem icons in a square grid, opened from the bar's
// expand_more button. Pinning is driven by ShellSettings.trayPinnedItems and
// trayInvertPinnedItems ("Make icons pinned by default").
Item {
    id: root

    property var hostWindow

    readonly property var items: {
        var all = SystemTray.items.values
        var out = []
        var pins = ShellSettings.trayPinnedItems || []
        var invert = ShellSettings.trayInvertPinnedItems
        for (var i = 0; i < all.length; i++) {
            var it = all[i]
            var inList = pins.indexOf(String(it.id || "")) >= 0
            var isPinned = invert ? !inList : inList
            if (!isPinned)
                out.push(it)
        }
        return out
    }

    implicitWidth: grid.implicitWidth
    implicitHeight: grid.implicitHeight

    GridLayout {
        id: grid
        anchors.centerIn: parent
        columns: Math.max(1, Math.ceil(Math.sqrt(root.items.length)))
        columnSpacing: Tokens.barTrayOverflowGap
        rowSpacing: Tokens.barTrayOverflowGap

        Repeater {
            model: root.items

            delegate: TrayItem {
                required property var modelData
                item: modelData
                hostWindow: root.hostWindow
                Layout.alignment: Qt.AlignCenter
            }
        }
    }
}
