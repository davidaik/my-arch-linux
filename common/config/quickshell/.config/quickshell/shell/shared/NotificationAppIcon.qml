import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "Tokens.js" as Tokens
import "NotificationText.js" as NotificationText

// Notification app icon — dots-hyprland NotificationAppIcon (D-219).
// Shaped badge (cookie, or VerySunny/SoftBurst in the error colour for critical
// notifications, D-314)
// showing the app icon, the notification image, or a suitable symbol fallback.
MaterialShape {
    id: root

    property string appIcon: ""
    property string summary: ""
    property var urgency: NotificationUrgency.Normal
    readonly property bool isUrgent: urgency === NotificationUrgency.Critical
    property string image: ""
    property var normalShape: MaterialShape.Shape.Cookie9Sided
    property real materialIconScale: 0.57
    property real appIconScale: 0.8
    property real smallAppIconScale: 0.49
    readonly property real materialIconSize: implicitSize * materialIconScale
    readonly property real appIconSize: implicitSize * appIconScale
    readonly property real smallAppIconSize: implicitSize * smallAppIconScale

    // `notify-send -i name` arrives as an image: shown like an app icon.
    function isThemeIcon(source) {
        return String(source || "").indexOf("image://icon/") === 0
    }
    // Empty when the icon theme does not have it; a symbol is shown instead.
    function iconSource(icon) {
        return icon === "" ? ""
            : icon.indexOf("/") === 0 ? "file://" + icon
            : icon.indexOf("file:") === 0 ? icon
            : Quickshell.iconPath(icon, true)
    }
    readonly property string iconUrl: iconSource(appIcon)
        || (isThemeIcon(image) ? iconSource(image.slice("image://icon/".length)) : "")
    readonly property bool hasPicture: image !== "" && !isThemeIcon(image)

    // Item.scale is the dots UI scale hook (default 1).
    implicitSize: 38 * scale
    property list<var> urgentShapes: [
        MaterialShape.Shape.VerySunny,
        MaterialShape.Shape.SoftBurst
    ]
    shape: isUrgent
        ? urgentShapes[Math.floor(Math.random() * urgentShapes.length)]
        : normalShape
    color: isUrgent ? Theme.c.colError
        : Theme.c.colSecondaryContainer

    Loader {
        id: materialSymbolLoader
        active: !root.hasPicture && root.iconUrl === ""
        anchors.fill: parent
        sourceComponent: MaterialSymbol {
            text: NotificationText.symbolFor(root.summary, root.isUrgent)
            anchors.fill: parent
            color: root.isUrgent ? Theme.c.colOnError
                : Theme.c.colOnSecondaryContainer
            iconSize: root.materialIconSize
        }
    }
    Loader {
        id: appIconLoader
        active: !root.hasPicture && root.iconUrl !== ""
        anchors.centerIn: parent
        sourceComponent: Image {
            width: root.appIconSize
            height: root.appIconSize
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            source: root.iconUrl
        }
    }
    Loader {
        id: notifImageLoader
        active: root.hasPicture
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent

            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"

                StyledImage {
                    anchors.fill: parent
                    source: root.image
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    antialiasing: true
                }
            }
            Loader {
                active: root.iconUrl !== ""
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                sourceComponent: Image {
                    width: root.smallAppIconSize
                    height: root.smallAppIconSize
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    source: root.iconUrl
                }
            }
        }
    }
}
