import QtQuick

// Crosshair overlay widget (dots overlay/crosshair/Crosshair.qml): a
// see-through frame with the crosshair content centred in it.
OverlayFrame {
    id: root

    identifier: "crosshair"
    title: "Crosshair"
    materialSymbol: "point_scan"

    fancyBorders: false // The crosshair must be see-through
    showCenterButton: true
    opacity: 1 // The crosshair content carries its own opacity
    showClickabilityButton: false
    clickthrough: true
    resizable: false

    contentItem: CrosshairContent {
        anchors.centerIn: parent
    }
}
