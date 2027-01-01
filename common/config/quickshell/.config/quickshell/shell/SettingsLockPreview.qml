import QtQuick
import Qt5Compat.GraphicalEffects
import "shared"

// A lock screen design drawn by the real LockSurface at a small size (D-336).
Item {
    id: root

    property string design: ShellSettings.lockDesign
    property real radius: 16

    implicitHeight: Math.round(width * 9 / 16)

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

        Loader {
            width: 1920
            height: 1080
            scale: root.width / width
            transformOrigin: Item.TopLeft
            // Drawn at full size and then reduced, which keeps small text clean.
            layer.enabled: true
            layer.mipmap: true
            layer.smooth: true
            // Stops with the page, like the clock preview.
            active: root.visible
            sourceComponent: LockSurface {
                preview: true
                design: root.design
                context: LockPreviewContext {}
            }
        }
    }
}
