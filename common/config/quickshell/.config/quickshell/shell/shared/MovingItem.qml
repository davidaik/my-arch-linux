import QtQuick

// Draws its children scaled and moved by a SurfaceMotion (D-357). It must fill
// the window, because the motion uses window coordinates.
Item {
    id: root

    required property SurfaceMotion motion

    transform: [
        Scale {
            origin.x: root.motion.pivot.x
            origin.y: root.motion.pivot.y
            xScale: root.motion.scale
            yScale: root.motion.scale
        },
        Translate {
            x: root.motion.shift.x
            y: root.motion.shift.y
        }
    ]
}
