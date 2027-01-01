import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Material-shape password dots for the in-shell lock screen (IDLE-4, D-180 —
// dots-hyprland PasswordChars parity).
//
// One shape per typed character, cycling through seven Material-style
// silhouettes (circle, rounded square, diamond, wide pill, tall pill, soft
// square, tilted burst) that pop in with the expressive fast spatial motion.
// Colour matches dots PasswordChars: each shape flashes the palette primary and
// settles into colOnLayer1 over 1 s (contrast on the colLayer1 field).
//
// Layout: shapes run left to right from the field's text start and one blinking
// caret sits right after the last shape (dots PasswordChars cursor). When the
// row outgrows the field it scrolls left so the newest shape and the caret stay
// visible. The TextInput keeps its own (transparent) text and its native caret
// is disabled (cursorVisible: false in LockSurface) so only this caret shows.
Item {
    id: root

    property int length: 0
    property color color: Theme.c.colOnLayer1
    // Settled colours, repeated over the shapes (D-336); `color` alone by default.
    property var colors: [color]
    property color flashColor: Theme.c.colPrimary
    property bool showCaret: true
    // dots PasswordChars: 20 px cell (charSize), 18 px shape inside it
    property real dotSize: 18
    property real dotSpacing: 2

    // Room reserved right of the last shape for the caret and its gap.
    readonly property real caretReserve: 8
    readonly property real caretGap: 4

    implicitWidth: length > 0 ? Math.min(length * (dotSize + dotSpacing), 400) : 0
    implicitHeight: dotSize + 6
    clip: true

    // Dots PasswordChars cycle Material shapes (shared MaterialShape, D-219).
    property list<var> shapes: [
        MaterialShape.Shape.Circle,
        MaterialShape.Shape.Square,
        MaterialShape.Shape.Diamond,
        MaterialShape.Shape.Pill,
        MaterialShape.Shape.Triangle,
        MaterialShape.Shape.Puffy,
        MaterialShape.Shape.Cookie4Sided
    ]

    // Left-aligned; shifts left only when the row plus caret no longer fits.
    readonly property real rowX: row.implicitWidth + caretReserve <= width
        ? 0
        : width - row.implicitWidth - caretReserve

    Row {
        id: row
        x: root.rowX
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.dotSpacing

        Repeater {
            model: root.length

            delegate: Item {
                id: slot

                required property int index

                width: root.dotSize
                height: root.dotSize + 6

                Item {
                    id: holder
                    width: root.dotSize
                    height: root.dotSize
                    anchors.centerIn: parent
                    scale: 0.35
                    opacity: 0

                    MaterialShape {
                        id: shape
                        anchors.centerIn: parent
                        color: root.flashColor
                        implicitSize: root.dotSize
                        shape: root.shapes[slot.index % root.shapes.length]
                    }

                    ParallelAnimation {
                        id: appear
                        NumberAnimation {
                            target: holder
                            property: "scale"
                            to: 1
                            duration: Theme.motion(Tokens.durationFastSpatial)
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: holder
                            property: "opacity"
                            to: 1
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.OutCubic
                        }
                        // dots PasswordChars: primary → colOnLayer1 over 1 s.
                        ColorAnimation {
                            target: shape
                            property: "color"
                            from: root.flashColor
                            to: root.colors[slot.index % root.colors.length]
                            duration: Theme.motion(1000)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Component.onCompleted: appear.start()
                }
            }
        }
    }

    // Blinking caret directly after the last shape.
    Rectangle {
        id: caret
        visible: root.length > 0 && root.showCaret
        x: row.x + row.implicitWidth + root.caretGap
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: root.dotSize + 2
        radius: 1
        color: root.color
    }

    Timer {
        id: blinkTimer
        interval: 530
        repeat: true
        running: root.length > 0 && root.showCaret
        onTriggered: caret.opacity = caret.opacity > 0.5 ? 0 : 1
    }

    onLengthChanged: {
        caret.opacity = 1
        if (root.length > 0 && root.showCaret)
            blinkTimer.restart()
    }
}
