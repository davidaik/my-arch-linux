import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.SystemTray
import "shared"
import "shared/Tokens.js" as Tokens

// System tray (BAR-5, D-170, D-197 — dots-hyprland SysTray): 20 px
// StatusNotifierItem icons with 15 px column spacing and a 19 px bullet
// separator, monochrome (desaturated + 10 % tint) by default. Pinned items
// show in the bar; unpinned items move to the expand_more overflow popup
// (TrayOverflow.qml). "Make icons pinned by default" inverts the direction of
// ShellSettings.trayPinnedItems (dots tray.invertPinnedItems); "Tint icons"
// toggles the monochrome effect (TrayItem.qml). Icons appear and disappear live
// from SystemTray.items (SHELL-4).
Item {
    id: root

    property var barWindow
    property var screen
    // Vertical mode for the left/right bar (D-195): one tray icon per row.
    property bool vertical: false
    // Bar on the bottom edge flips the overflow arrow like dots invertSide.
    property bool invertSide: false
    // Bullet after the icons; an island needs none (D-324).
    property bool showSeparator: true
    readonly property bool shown: SystemTray.items.values.length > 0

    readonly property var pinnedItems: {
        var all = SystemTray.items.values
        var out = []
        var pins = ShellSettings.trayPinnedItems || []
        var invert = ShellSettings.trayInvertPinnedItems
        for (var i = 0; i < all.length; i++) {
            var it = all[i]
            var inList = pins.indexOf(String(it.id || "")) >= 0
            if (invert ? !inList : inList)
                out.push(it)
        }
        return out
    }
    readonly property var unpinnedItems: {
        var all = SystemTray.items.values
        var out = []
        var pins = ShellSettings.trayPinnedItems || []
        var invert = ShellSettings.trayInvertPinnedItems
        for (var i = 0; i < all.length; i++) {
            var it = all[i]
            var inList = pins.indexOf(String(it.id || "")) >= 0
            if (invert ? inList : !inList)
                out.push(it)
        }
        return out
    }

    implicitWidth: gridLayout.implicitWidth
    implicitHeight: gridLayout.implicitHeight
    visible: shown

    GridLayout {
        id: gridLayout
        anchors {
            verticalCenter: parent.verticalCenter
            horizontalCenter: parent.horizontalCenter
        }
        columns: root.vertical ? 1 : -1
        columnSpacing: Tokens.barTrayGap
        rowSpacing: Tokens.barTrayRowGap

        BarButton {
            visible: root.unpinnedItems.length > 0
            toggled: ShellState.panel === "tray"
            implicitWidth: Tokens.barTrayOverflowSize
            implicitHeight: Tokens.barTrayOverflowSize
            Layout.alignment: Qt.AlignVCenter
            onClicked: {
                var pos = root.mapToItem(null, root.width / 2, 0)
                ShellState.togglePanel("tray",
                    root.screen || ShellState.activeScreen, pos.x)
            }

            Icon {
                anchors.centerIn: parent
                name: "expand_more"
                size: Tokens.fontSizeLarger
                color: ShellState.panel === "tray"
                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer2
                rotation: (ShellState.panel === "tray" ? 180 : 0)
                    - (90 * (root.vertical ? 1 : 0))
                    + (180 * (root.invertSide ? 1 : 0))
                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Repeater {
            model: root.pinnedItems

            delegate: TrayItem {
                required property var modelData
                item: modelData
                hostWindow: root.barWindow
                Layout.alignment: Qt.AlignVCenter
            }
        }

        // Separator bullet between the tray icons and the indicator cluster.
        StyledText {
            visible: root.showSeparator
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            text: "•"
            color: Theme.c.colSubtext
            font.pixelSize: Theme.fs(Tokens.barIndicatorIconSize)
        }
    }
}
