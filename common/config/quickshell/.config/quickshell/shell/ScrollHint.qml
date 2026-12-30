import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Hover scroll hint at the left/right bar edge (dots-hyprland ScrollHint, D-170):
// three stacked 14 px glyphs (up, action icon, down) with -5 px spacing, faded
// in while the bar side is hovered.
Item {
    id: root

    property bool reveal: false
    property string icon: "light_mode"
    property string side: "left"

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight
    opacity: reveal ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.OutCubic
        }
    }

    Column {
        id: column
        anchors.fill: parent
        spacing: -5

        Icon {
            name: "keyboard_arrow_up"
            size: Tokens.barScrollHintSize
            color: Theme.c.colSubtext
        }
        Icon {
            name: root.icon
            size: Tokens.barScrollHintSize
            color: Theme.c.colSubtext
        }
        Icon {
            name: "keyboard_arrow_down"
            size: Tokens.barScrollHintSize
            color: Theme.c.colSubtext
        }
    }
}
