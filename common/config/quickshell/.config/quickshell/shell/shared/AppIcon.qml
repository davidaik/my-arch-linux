import QtQuick
import Quickshell
import "Tokens.js" as Tokens

// Application icon — dots-hyprland AppIcon (D-219). Dots wraps Kirigami.Icon;
// here the icon theme lookup goes through Quickshell.iconPath so no Kirigami
// dependency is needed. Set `icon` to an icon-theme name.
Item {
    id: root

    property string icon: ""
    property real implicitSize: 26

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Image {
        anchors.fill: parent
        source: root.icon !== "" ? Quickshell.iconPath(root.icon, "image-missing")
            : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
    }
}
