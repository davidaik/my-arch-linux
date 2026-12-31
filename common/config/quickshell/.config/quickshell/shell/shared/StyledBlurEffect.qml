import QtQuick
import QtQuick.Effects

// Saturated blur effect used behind blurred surfaces — dots-hyprland
// StyledBlurEffect (D-219). Bind `wallpaper` to the image/canvas to blur.
MultiEffect {
    id: root

    property Item wallpaper

    source: wallpaper
    anchors.fill: wallpaper
    saturation: 0.2
    blurEnabled: true
    blurMax: 100
    blur: 1
}
