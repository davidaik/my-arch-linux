import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Navigation rail container — dots-hyprland NavigationRail (D-219).
// Window layout holding the rail buttons on the left and the content pane.
ColumnLayout {
    id: root

    property bool expanded: true
    property int currentIndex: 0
    spacing: Tokens.gapSmall
}
