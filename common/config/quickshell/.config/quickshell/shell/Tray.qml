import QtQuick
import Quickshell.Services.SystemTray
import "shared"
import "shared/Tokens.js" as Tokens

// System tray (BAR-5): StatusNotifierItem icons; left click activates or opens
// the item's menu, right click opens the menu, middle click secondary action.
// Icons appear and disappear live from SystemTray.items (SHELL-4). No overflow
// handling in v1.
Row {
    id: root

    property var barWindow

    spacing: Tokens.gapTiny
    visible: SystemTray.items.values.length > 0
    // Row is a Positioner: implicitHeight is read-only (computed from children);
    // set height instead (D-122).
    height: Tokens.barHeight

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: trayItem
            required property var modelData
            readonly property bool hasIcon: String(modelData.icon || "") !== ""

            width: 26
            height: 28

            Image {
                id: trayImage
                anchors.centerIn: parent
                width: 18
                height: 18
                visible: trayItem.hasIcon
                source: trayItem.hasIcon ? trayItem.modelData.icon : ""
                sourceSize.width: 36
                sourceSize.height: 36
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Icon {
                anchors.centerIn: parent
                visible: !trayItem.hasIcon
                name: "widgets"
                size: Tokens.iconSize
                color: Theme.c.colOnLayer0
            }

            MouseArea {
                id: trayMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    var item = trayItem.modelData
                    if (!item)
                        return
                    var openMenu = (mouse.button === Qt.RightButton)
                        || (mouse.button === Qt.LeftButton && item.onlyMenu && item.hasMenu)
                    if (openMenu && item.hasMenu && root.barWindow) {
                        var pos = root.barWindow.itemPosition(trayItem)
                        item.display(root.barWindow, Math.round(pos.x + trayItem.width / 2),
                            Math.round(pos.y + trayItem.height))
                        return
                    }
                    if (mouse.button === Qt.LeftButton)
                        item.activate()
                    else
                        item.secondaryActivate()
                }
            }
        }
    }
}
