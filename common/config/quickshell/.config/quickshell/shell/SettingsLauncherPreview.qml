import QtQuick
import QtQuick.Effects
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
            id: picture
            anchors.fill: parent
            source: ShellSettings.wallpaper === "" ? "" : "file://" + encodeURI(ShellSettings.wallpaper)
            sourceSize.width: 640
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // The blur that Hyprland gives the real launcher (D-355).
        MultiEffect {
            id: frost
            readonly property var view: launcher.item?.view ?? null
            readonly property bool whole: root.design === "stage"
                || ShellSettings.launcherBlurBackground
            anchors.fill: parent
            source: picture
            visible: ShellSettings.blur && picture.status === Image.Ready
            blurEnabled: true
            blur: 1
            blurMax: 24
            autoPaddingEnabled: false
            maskEnabled: !whole
            maskSource: surfaces
        }
        Item {
            id: surfaces
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Repeater {
                model: frost.whole ? [] : [frost.view?.barSurface, frost.view?.panelSurface]
                Rectangle {
                    required property var modelData
                    readonly property real factor: root.width / 1920
                    readonly property point origin: modelData && modelData.height >= 0
                        ? modelData.mapToItem(frost.view, 0, 0) : Qt.point(0, 0)
                    x: origin.x * factor
                    y: origin.y * factor
                    width: (modelData?.width ?? 0) * factor
                    height: (modelData?.height ?? 0) * factor
                    radius: (modelData?.radius ?? 0) * factor
                }
            }
        }
        Loader {
            id: launcher
            width: 1920
            height: 1080
            scale: root.width / width
            transformOrigin: Item.TopLeft
            layer.enabled: true
            layer.mipmap: true
            layer.smooth: true
            active: root.visible
            sourceComponent: Item {
                readonly property var view: style.item
                LauncherModel {
                    id: model
                    style: root.design
                }
                Loader {
                    id: style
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
