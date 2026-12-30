import QtQuick
import QtQuick.Effects
import Quickshell.Services.SystemTray
import "shared"
import "shared/Tokens.js" as Tokens

// One system tray icon (BAR-5, D-170, D-197 — dots-hyprland SysTrayItem):
// 20 px StatusNotifierItem icon, monochrome (desaturated + 10 % colOnLayer0
// tint) by default or the original coloured icon when "Tint icons" is off.
// Left click activates or opens the item's menu, right click opens the menu,
// middle click secondary action.
Item {
    id: root

    property var item
    property var hostWindow

    readonly property bool hasIcon: String(item ? (item.icon || "") : "") !== ""
    readonly property bool monochrome: ShellSettings.trayMonochromeIcons

    implicitWidth: Tokens.barTrayIconSize
    implicitHeight: Tokens.barTrayIconSize

    Image {
        id: trayImage
        anchors.fill: parent
        visible: !root.monochrome && root.hasIcon
        source: root.hasIcon ? root.item.icon : ""
        sourceSize.width: Tokens.barTrayIconSize * 2
        sourceSize.height: Tokens.barTrayIconSize * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MultiEffect {
        anchors.fill: trayImage
        visible: root.monochrome && root.hasIcon
        source: trayImage
        saturation: -Tokens.barTrayDesaturation
        colorization: Tokens.barTrayTint
        colorizationColor: Theme.c.colOnLayer0
    }

    Icon {
        anchors.centerIn: parent
        visible: !root.hasIcon
        name: "widgets"
        size: Tokens.fontSizeNormal
        color: Theme.c.colOnLayer0
    }

    MouseArea {
        id: trayMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            var trayItem = root.item
            if (!trayItem)
                return
            var openMenu = (mouse.button === Qt.RightButton)
                || (mouse.button === Qt.LeftButton && trayItem.onlyMenu
                    && trayItem.hasMenu)
            if (openMenu && trayItem.hasMenu && root.hostWindow) {
                var pos = root.hostWindow.itemPosition(root)
                trayItem.display(root.hostWindow,
                    Math.round(pos.x + root.width / 2),
                    Math.round(pos.y + root.height))
                return
            }
            if (mouse.button === Qt.LeftButton)
                trayItem.activate()
            else
                trayItem.secondaryActivate()
        }
    }
}
