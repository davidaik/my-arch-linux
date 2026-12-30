import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Fade-in/out loader (dots-hyprland FadeLoader, D-201): keeps the source
// component active only while visible (opacity > 0) and optionally animates
// the opacity change with the dots fast motion.
Loader {
    id: root

    property bool shown: true
    property alias fade: opacityBehavior.enabled

    opacity: shown ? 1 : 0
    visible: opacity > 0
    active: opacity > 0

    Behavior on opacity {
        id: opacityBehavior
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.OutCubic
        }
    }
}
