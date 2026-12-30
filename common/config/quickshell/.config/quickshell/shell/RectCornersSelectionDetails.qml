import QtQuick
import QtQuick.Shapes
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Rectangular selection visuals (dots-hyprland
// regionSelector/RectCornersSelectionDetails.qml): darken everything outside
// the region with a huge-border transparent rectangle, draw a dashed selection
// border (breathing while a recording runs), the region size label and the
// optional aim lines following the pointer.
Item {
    id: root

    required property real regionX
    required property real regionY
    required property real regionWidth
    required property real regionHeight
    required property real mouseX
    required property real mouseY
    required property color color
    required property color overlayColor

    property bool showAimLines: ShellSettings.regionShowAimLines
    property bool breathingBorderOnly: false

    // Overlay to darken everything around the selected region.
    Rectangle {
        id: darkenOverlay
        z: 1
        visible: !root.breathingBorderOnly
        x: root.regionX - darkenOverlay.border.width
        y: root.regionY - darkenOverlay.border.width
        width: Math.max(0, root.regionWidth) + darkenOverlay.border.width * 2
        height: Math.max(0, root.regionHeight) + darkenOverlay.border.width * 2
        color: "transparent"
        border.color: root.overlayColor
        border.width: Math.max(root.width, root.height)
    }

    // Dashed selection border.
    Shape {
        id: selectionBorder
        z: 9
        visible: root.regionWidth > 0 && root.regionHeight > 0
        x: Math.round(root.regionX)
        y: Math.round(root.regionY)
        width: Math.round(root.regionWidth)
        height: Math.round(root.regionHeight)

        ShapePath {
            strokeColor: root.color
            strokeWidth: 1
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [8, 4]
            startX: 0
            startY: 0
            PathLine { x: selectionBorder.width; y: 0 }
            PathLine { x: selectionBorder.width; y: selectionBorder.height }
            PathLine { x: 0; y: selectionBorder.height }
            PathLine { x: 0; y: 0 }
        }

        // Breathing while recording (post-selection phase).
        opacity: 0.9
        SequentialAnimation on opacity {
            running: root.breathingBorderOnly
            loops: Animation.Infinite
            NumberAnimation { from: 0.9; to: 0.3; duration: 1200; easing.type: Easing.InOutQuad }
            NumberAnimation { from: 0.3; to: 0.9; duration: 1200; easing.type: Easing.InOutQuad }
        }
    }

    Text {
        z: 2
        visible: !root.breathingBorderOnly && root.regionWidth > 0 && root.regionHeight > 0
        x: Math.round(root.regionX + root.regionWidth) - width
        y: Math.round(root.regionY + root.regionHeight) + Tokens.gapSmall
        color: root.color
        text: `${Math.round(root.regionWidth)} x ${Math.round(root.regionHeight)}`
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    // Aim lines following the pointer.
    Rectangle {
        visible: root.showAimLines && !root.breathingBorderOnly
        opacity: 0.2
        z: 2
        x: root.mouseX
        y: 0
        width: 1
        height: root.height
        color: root.color
    }
    Rectangle {
        visible: root.showAimLines && !root.breathingBorderOnly
        opacity: 0.2
        z: 2
        x: 0
        y: root.mouseY
        width: root.width
        height: 1
        color: root.color
    }
}
