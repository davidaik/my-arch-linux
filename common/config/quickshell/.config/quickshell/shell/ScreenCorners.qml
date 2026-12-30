import QtQuick
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Full-screen fake screen rounding (SETTINGS-2, D-195, dots-hyprland
// ScreenCorners): four 23 px black RoundCorner overlays per monitor on the
// overlay layer, drawn in the four screen corners. Shown per the
// ShellSettings.fakeScreenRounding setting (0 none, 1 always, 2 when not
// fullscreen — the dots default) and hidden on a monitor while that monitor's
// active workspace is fullscreen. The windows have an empty input mask so
// clicks fall through to whatever is underneath (the dots corner-open
// interaction is not adopted — D-195).
Item {
    id: root

    Variants {
        model: Quickshell.screens

        Scope {
            id: monitorScope
            property var modelData

            property var screen: modelData
            property bool fullscreen: ShellState.monitorFullscreen(monitorScope.screen)

            component CornerWindow: PanelWindow {
                id: cornerWindow

                property var corner: RoundCorner.Corner.TopLeft

                screen: monitorScope.screen
                visible: ShellSettings.fakeScreenRounding === 1
                    || (ShellSettings.fakeScreenRounding === 2
                        && !monitorScope.fullscreen)
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                WlrLayershell.namespace: "quickshell:screenCorners"
                mask: Region {}

                anchors {
                    top: cornerWindow.corner === RoundCorner.Corner.TopLeft
                        || cornerWindow.corner === RoundCorner.Corner.TopRight
                    bottom: cornerWindow.corner === RoundCorner.Corner.BottomLeft
                        || cornerWindow.corner === RoundCorner.Corner.BottomRight
                    left: cornerWindow.corner === RoundCorner.Corner.TopLeft
                        || cornerWindow.corner === RoundCorner.Corner.BottomLeft
                    right: cornerWindow.corner === RoundCorner.Corner.TopRight
                        || cornerWindow.corner === RoundCorner.Corner.BottomRight
                }
                implicitWidth: Tokens.barScreenRounding
                implicitHeight: Tokens.barScreenRounding

                RoundCorner {
                    anchors.fill: parent
                    corner: cornerWindow.corner
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colScrim
                }
            }

            CornerWindow {
                corner: RoundCorner.Corner.TopLeft
            }
            CornerWindow {
                corner: RoundCorner.Corner.TopRight
            }
            CornerWindow {
                corner: RoundCorner.Corner.BottomLeft
            }
            CornerWindow {
                corner: RoundCorner.Corner.BottomRight
            }
        }
    }
}
