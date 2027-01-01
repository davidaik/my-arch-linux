import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// 44 px round icon button with a tooltip, used all over the Files window
// (D-300). Pins the size once: the shared ToolbarButton sets
// Layout.fillHeight, which stretched the toolbar to the window height (D-293).
IconToolbarButton {
    id: root

    property string tooltip: ""
    property string tooltipPlacement: "bottom"
    property real size: Tokens.touchTarget

    Layout.fillHeight: false
    Layout.preferredWidth: size
    Layout.preferredHeight: size
    Layout.alignment: Qt.AlignVCenter
    implicitHeight: size

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled && !root.down
        placement: root.tooltipPlacement
        delay: Tokens.durationDefaultSpatial
    }
}
