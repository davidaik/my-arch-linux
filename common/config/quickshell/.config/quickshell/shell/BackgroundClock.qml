import QtQuick
import "shared"

// Desktop background clock widget (D-201): placement/drag via BackgroundWidget
// around the shared ClockContent.
BackgroundWidget {
    id: root

    placementStrategy: ShellSettings.bgClockPlacementStrategy
    widgetX: ShellSettings.bgClockX
    widgetY: ShellSettings.bgClockY
    wallpaperPath: ShellSettings.wallpaper
    needsColText: ShellSettings.bgClockStyle === "digital"
        && !ShellSettings.bgClockShowOnlyWhenLocked

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    onMoved: (nx, ny) => ShellSettings.setBgClockPosition(nx, ny)

    ClockContent {
        id: content
        anchors.centerIn: parent
        locked: false
        colText: root.colText
        positionX: root.x
        screenWidth: root.screenW
    }
}
