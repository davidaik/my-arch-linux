import QtQuick
import "../shared"
import "../shared/Tokens.js" as Tokens

// Display button (BAR-9, BAR-4 right cluster): opens the display menu (wired in
// Phase 7).
ShellButton {
    id: root

    compact: true
    iconSize: Tokens.iconSize
    icon: "monitor"
    text: ""
}
