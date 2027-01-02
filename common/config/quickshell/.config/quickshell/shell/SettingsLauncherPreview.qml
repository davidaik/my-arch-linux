import QtQuick
import Qt5Compat.GraphicalEffects
import "shared"

// The real launcher on the wallpaper, reduced to a card (SETTINGS-6, D-354). Its
// model never becomes active, so it takes no keys and starts nothing.
Item {
    id: root

    property string design: ShellSettings.launcherStyle
    property real radius: 16

    implicitHeight: Math.round(width * 9 / 16)
    enabled: false

    Item {
        id: screen
        anchors.fill: parent
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: screen.width
                height: screen.height
                radius: root.radius
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.c.colLayer0Base
        }
        Image {
            anchors.fill: parent
            source: ShellSettings.wallpaper === "" ? "" : "file://" + encodeURI(ShellSettings.wallpaper)
            sourceSize.width: 640
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Loader {
            width: 1920
            height: 1080
            scale: root.width / width
            transformOrigin: Item.TopLeft
            layer.enabled: true
            layer.mipmap: true
            layer.smooth: true
            active: root.visible
            sourceComponent: Item {
                LauncherModel {
                    id: model
                    style: root.design
                }
                Loader {
                    anchors.fill: parent
                    sourceComponent: root.design === "stage" ? stage : shelf
                    Component {
                        id: shelf
                        LauncherShelf { launcher: model }
                    }
                    Component {
                        id: stage
                        LauncherStage { launcher: model }
                    }
                }
            }
        }
    }
}
