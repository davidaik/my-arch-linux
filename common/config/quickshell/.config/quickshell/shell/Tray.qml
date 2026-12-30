import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.SystemTray
import "shared"
import "shared/Tokens.js" as Tokens

// System tray (BAR-5, D-170 — dots-hyprland SysTray): 20 px StatusNotifierItem
// icons with 15 px column spacing, slightly desaturated (dots defaults:
// monochromeIcons + 10% colOnLayer0 tint) and a 19 px bullet separator.
// Left click activates or opens the item's menu, right click opens the menu,
// middle click secondary action. Icons appear and disappear live from
// SystemTray.items (SHELL-4). No overflow handling in v1.
Item {
    id: root

    property var barWindow
    // Vertical mode for the left/right bar (D-195): one tray icon per row.
    property bool vertical: false

    implicitWidth: gridLayout.implicitWidth
    implicitHeight: gridLayout.implicitHeight
    visible: SystemTray.items.values.length > 0

    GridLayout {
        id: gridLayout
        anchors {
            verticalCenter: parent.verticalCenter
            horizontalCenter: parent.horizontalCenter
        }
        columns: root.vertical ? 1 : -1
        columnSpacing: Tokens.barTrayGap
        rowSpacing: Tokens.barTrayRowGap

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: trayItem
                required property var modelData
                readonly property bool hasIcon: String(modelData.icon || "") !== ""

                width: Tokens.barTrayIconSize
                height: Tokens.barTrayIconSize

                Image {
                    id: trayImage
                    anchors.fill: parent
                    visible: false
                    source: trayItem.hasIcon ? trayItem.modelData.icon : ""
                    sourceSize.width: Tokens.barTrayIconSize * 2
                    sourceSize.height: Tokens.barTrayIconSize * 2
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                MultiEffect {
                    anchors.fill: trayImage
                    visible: trayItem.hasIcon
                    source: trayImage
                    saturation: -Tokens.barTrayDesaturation
                    colorization: Tokens.barTrayTint
                    colorizationColor: Theme.c.colOnLayer0
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !trayItem.hasIcon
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
                        var item = trayItem.modelData
                        if (!item)
                            return
                        var openMenu = (mouse.button === Qt.RightButton)
                            || (mouse.button === Qt.LeftButton && item.onlyMenu && item.hasMenu)
                        if (openMenu && item.hasMenu && root.barWindow) {
                            var pos = root.barWindow.itemPosition(trayItem)
                            item.display(root.barWindow,
                                Math.round(pos.x + trayItem.width / 2),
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

        // Separator bullet between the tray icons and the indicator cluster.
        Text {
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            text: "•"
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barIndicatorIconSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
