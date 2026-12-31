import QtQuick

// Pointer-cursor interaction layer — dots-hyprland PointingHandInteraction
// (D-219). Forwards presses to the control underneath (does not consume).
MouseArea {
    anchors.fill: parent
    onPressed: (mouse) => mouse.accepted = false
    cursorShape: Qt.PointingHandCursor
}
