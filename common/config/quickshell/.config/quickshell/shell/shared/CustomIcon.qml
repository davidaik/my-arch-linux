import QtQuick
import Quickshell
import QtQuick.Effects
import "Tokens.js" as Tokens

// Bundled or external icon with optional tint — dots-hyprland CustomIcon
// (D-219). `iconFolder` defaults to the bundled assets/icons directory.
Item {
    id: root

    property bool colorize: false
    property color color: Theme.c.colOnLayer0
    property string source: ""
    property string iconFolder: Qt.resolvedUrl(
        Quickshell.shellPath("assets/icons"))
    width: 30
    height: 30

    Image {
        id: iconImage
        anchors.fill: parent
        visible: !root.colorize
        source: {
            var fullPath = root.iconFolder + "/" + root.source
            if (root.iconFolder && root.source)
                return fullPath
            return root.source
        }
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(root.width, root.height)
        asynchronous: true
    }

    Loader {
        active: root.colorize
        anchors.fill: parent
        sourceComponent: MultiEffect {
            source: iconImage
            anchors.fill: iconImage
            colorization: 1
            colorizationColor: root.color
            brightness: 1 - root.color.hslLightness
        }
    }
}
