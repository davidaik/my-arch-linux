import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens

// Notification app icon — dots-hyprland NotificationAppIcon (D-219).
// Shaped badge (circle, or VerySunny/SoftBurst for critical notifications)
// showing the app icon, the notification image, or a suitable symbol fallback.
MaterialShape {
    id: root

    property string appIcon: ""
    property string summary: ""
    property var urgency: NotificationUrgency.Normal
    readonly property bool isUrgent: urgency === NotificationUrgency.Critical
    property string image: ""
    property var normalShape: MaterialShape.Shape.Circle
    property real materialIconScale: 0.57
    property real appIconScale: 0.8
    property real smallAppIconScale: 0.49
    readonly property real materialIconSize: implicitSize * materialIconScale
    readonly property real appIconSize: implicitSize * appIconScale
    readonly property real smallAppIconSize: implicitSize * smallAppIconScale

    // Item.scale is the dots UI scale hook (default 1).
    implicitSize: 38 * scale
    property list<var> urgentShapes: [
        MaterialShape.Shape.VerySunny,
        MaterialShape.Shape.SoftBurst
    ]
    shape: isUrgent
        ? urgentShapes[Math.floor(Math.random() * urgentShapes.length)]
        : normalShape
    color: isUrgent ? Theme.c.colPrimaryContainer
        : Theme.c.colSecondaryContainer

    Loader {
        id: materialSymbolLoader
        active: root.appIcon === "" && root.image === ""
        anchors.fill: parent
        sourceComponent: MaterialSymbol {
            text: root.isUrgent ? "priority_high" : "notifications"
            anchors.fill: parent
            color: root.isUrgent ? Theme.c.colOnPrimaryContainer
                : Theme.c.colOnSecondaryContainer
            iconSize: root.materialIconSize
        }
    }
    Loader {
        id: appIconLoader
        active: root.image === "" && root.appIcon !== ""
        anchors.centerIn: parent
        sourceComponent: Image {
            width: root.appIconSize
            height: root.appIconSize
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            source: Quickshell.iconPath(root.appIcon, "image-missing")
        }
    }
    Loader {
        id: notifImageLoader
        active: root.image !== ""
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent

            StyledImage {
                id: notifImage
                anchors.fill: parent
                source: root.image
                fillMode: Image.PreserveAspectCrop
                cache: false
                antialiasing: true
            }
            Loader {
                active: root.appIcon !== ""
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                sourceComponent: Image {
                    width: root.smallAppIconSize
                    height: root.smallAppIconSize
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    source: Quickshell.iconPath(root.appIcon, "image-missing")
                }
            }
        }
    }
}
