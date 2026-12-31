import QtQuick
import Quickshell
import Quickshell.Wayland

// Fullscreen polkit layer window — dots-hyprland FullscreenPolkitWindow
// (D-219). Our session uses hyprpolkitagent instead (D-83), but the shared
// widget exists so a shell-local polkit UI can reuse it: set `active` and
// provide a `contentComponent`, and it mounts one overlay layer window per
// screen.
Scope {
    id: root

    property bool active: false
    required property Component contentComponent

    Loader {
        active: root.active
        sourceComponent: Variants {
            model: Quickshell.screens
            delegate: PanelWindow {
                id: panelWindow
                required property var modelData
                screen: modelData

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }

                color: "transparent"
                WlrLayershell.namespace: "quickshell:polkit"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                WlrLayershell.layer: WlrLayer.Overlay
                exclusionMode: ExclusionMode.Ignore

                Loader {
                    anchors.fill: parent
                    sourceComponent: root.contentComponent
                }
            }
        }
    }
}
