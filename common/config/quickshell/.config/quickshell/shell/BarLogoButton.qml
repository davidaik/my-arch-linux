import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Left logo button of the bar (BAR-2, D-170 — dots-hyprland LeftSidebarButton):
// a 29.5 px circle (5 px padding + 19.5 px icon) that opens the app launcher.
// The icon is the bundled distro logo (Icons.distroIcon → arch-symbolic) or
// the logo named by ShellSettings.topLeftIcon (`spark`, `arch`, …; D-186).
// `showHover` highlights it while the pointer is anywhere on the bar's left
// side (dots binds it to the left-side MouseArea).
BarButton {
    id: root

    implicitWidth: Tokens.barLogoSize
    implicitHeight: Tokens.barLogoSize
    toggled: ShellState.overlay === "launcher"

    BundledIcon {
        anchors.centerIn: parent
        name: Icons.logoName(ShellSettings.topLeftIcon)
        fallback: Icons.distroIcon
        size: Tokens.barLogoIconSize
        color: root.toggled ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer0
    }
}
