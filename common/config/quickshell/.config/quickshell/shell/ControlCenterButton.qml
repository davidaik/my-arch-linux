import QtQuick
import "../shared"
import "../shared/Tokens.js" as Tokens

// Control center button (BAR-13, BAR-4 right cluster): opens the control center
// panel (anchored under the bar button, D-21; panel contents land in Phase 7).
ShellButton {
    id: root

    compact: true
    iconSize: Tokens.iconSize
    icon: "tune"
    text: ""
}
