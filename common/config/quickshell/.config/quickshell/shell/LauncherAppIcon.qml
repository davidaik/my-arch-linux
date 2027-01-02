import QtQuick
import Quickshell
import Quickshell.Widgets
import "shared"
import "shared/Tokens.js" as Tokens

// App icon of the launcher with a dot below while the app runs (LAUNCH-8). Apps
// whose icon is not in the icon theme get a symbol, like in the dock (LAUNCH-4).
Item {
    id: root

    property string icon: ""
    property string symbol: "apps"
    property real size: Tokens.launcherSystemIconSize
    property bool running: false
    property color color: Theme.c.m3onSurface
    readonly property string path: icon === "" ? "" : Quickshell.iconPath(icon, true)

    implicitWidth: size
    implicitHeight: size

    IconImage {
        anchors.fill: parent
        visible: root.path !== ""
        source: root.path
    }
    Icon {
        anchors.centerIn: parent
        visible: root.path === ""
        name: root.symbol
        size: Math.round(root.size * 0.8)
        color: root.color
    }
    Rectangle {
        visible: root.running
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 1
        width: Tokens.launcherRunningDot
        height: width
        radius: width / 2
        color: Theme.c.colPrimary
    }
}
