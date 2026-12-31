import QtQuick
import Quickshell
import Quickshell.Wayland

// Keep-awake idle inhibitor — dots-hyprland `Idle` service (D-227, CC-2).
// Holds a Quickshell IdleInhibitor on a zero-size masked layer surface while
// `ShellState.idleInhibited` is on (persisted in ~/.config/quickshell-state).
Item {
    id: root

    IdleInhibitor {
        id: idleInhibitor
        enabled: ShellState.idleInhibited
        window: PanelWindow {
            implicitWidth: 0
            implicitHeight: 0
            color: "transparent"
            exclusiveZone: 0
            anchors {
                right: true
                bottom: true
            }
            mask: Region {
                item: null
            }
        }
    }
}
