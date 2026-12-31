import QtQuick

// Circular rectangle shorthand — dots-hyprland Circle (D-219).
Rectangle {
    id: root
    property real diameter: 24

    implicitWidth: diameter
    implicitHeight: diameter
    radius: diameter / 2
}
