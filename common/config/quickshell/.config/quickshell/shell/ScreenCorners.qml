import QtQuick
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Full-screen fake screen rounding + corner-open interaction (SETTINGS-2,
// D-195, D-205, dots-hyprland ScreenCorners): four 23 px black RoundCorner
// overlays per monitor on the overlay layer, drawn in the four screen corners.
// Shown per the ShellSettings.fakeScreenRounding setting (0 none, 1 always,
// 2 when not fullscreen — the dots default) and hidden on a monitor while
// that monitor's active workspace is fullscreen.
//
// D-205 adopts the dots corner-open interaction (previously skipped by D-195):
// an interaction region at each active corner (top/bottom per
// ShellSettings.cornerOpenBottom, sized by cornerOpenRegionWidth/Height)
// toggles the left sidebar on left corners (ShellState.toggleSidebarLeft) and
// the right sidebar control center on right corners
// (ShellState.togglePanel("control", screen, -1)), with optional clickless
// hover open (cornerOpenClickless) and absolute-corner hover
// (cornerOpenClicklessCornerEnd + cornerOpenClicklessCornerVerticalOffset),
// brightness (left) / volume (right) value scroll (cornerOpenValueScroll) and
// a visualising rectangle (cornerOpenVisualize). The window mask only covers
// the active interaction region so clicks elsewhere fall through; the
// interaction is disabled on fullscreen monitors.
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
                property string pendingOsdKind: "brightness"

                readonly property bool isTop: corner === RoundCorner.Corner.TopLeft
                    || corner === RoundCorner.Corner.TopRight
                readonly property bool isBottom: corner === RoundCorner.Corner.BottomLeft
                    || corner === RoundCorner.Corner.BottomRight
                readonly property bool isLeft: corner === RoundCorner.Corner.TopLeft
                    || corner === RoundCorner.Corner.BottomLeft
                readonly property bool isRight: corner === RoundCorner.Corner.TopRight
                    || corner === RoundCorner.Corner.BottomRight
                readonly property bool interactionActive: ShellSettings.cornerOpenEnable
                    && !monitorScope.fullscreen
                    && ShellSettings.cornerOpenBottom === isBottom

                function triggerCornerAction() {
                    if (cornerWindow.isLeft) {
                        ShellState.toggleSidebarLeft(monitorScope.screen)
                    } else if (ShellState.panel === "control") {
                        ShellState.closePanel()
                    } else {
                        ShellState.togglePanel("control", monitorScope.screen, -1)
                    }
                }

                function adjustCornerValue(up) {
                    if (cornerWindow.isLeft) {
                        Quickshell.execDetached(["brightnessctl", "-q", "set",
                            up ? "5%+" : "5%-"])
                        cornerWindow.pendingOsdKind = "brightness"
                        cornerOsdTimer.restart()
                    } else {
                        Quickshell.execDetached(up
                            ? ["wpctl", "set-volume", "-l", "1.0",
                                "@DEFAULT_AUDIO_SINK@", "5%+"]
                            : ["wpctl", "set-volume",
                                "@DEFAULT_AUDIO_SINK@", "5%-"])
                        cornerWindow.pendingOsdKind = "volume"
                        cornerOsdTimer.restart()
                    }
                }

                screen: monitorScope.screen
                visible: ShellSettings.fakeScreenRounding === 1
                    || (ShellSettings.fakeScreenRounding === 2
                        && !monitorScope.fullscreen)
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                WlrLayershell.namespace: "quickshell:screenCorners"
                mask: Region {
                    item: interactionLoader.active ? interactionLoader : null
                }

                anchors {
                    top: cornerWindow.isTop
                    bottom: cornerWindow.isBottom
                    left: cornerWindow.isLeft
                    right: cornerWindow.isRight
                }
                implicitWidth: Math.max(Tokens.barScreenRounding,
                    interactionLoader.active
                        ? ShellSettings.cornerOpenRegionWidth : 0)
                implicitHeight: Math.max(Tokens.barScreenRounding,
                    interactionLoader.active
                        ? ShellSettings.cornerOpenRegionHeight : 0)

                Timer {
                    id: cornerOsdTimer
                    interval: 80
                    repeat: false
                    onTriggered: ShellState.showOsd(cornerWindow.pendingOsdKind)
                }

                RoundCorner {
                    anchors.fill: parent
                    corner: cornerWindow.corner
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colScrim
                }

                Loader {
                    id: interactionLoader
                    active: cornerWindow.interactionActive
                    anchors {
                        top: cornerWindow.isTop ? parent.top : undefined
                        bottom: cornerWindow.isBottom ? parent.bottom : undefined
                        left: cornerWindow.isLeft ? parent.left : undefined
                        right: cornerWindow.isRight ? parent.right : undefined
                    }
                    sourceComponent: cornerInteractionComponent
                }

                Component {
                    id: cornerInteractionComponent

                    Item {
                        implicitWidth: ShellSettings.cornerOpenRegionWidth
                        implicitHeight: ShellSettings.cornerOpenRegionHeight

                        Rectangle {
                            visible: ShellSettings.cornerOpenVisualize
                            anchors.fill: parent
                            color: Theme.c.colPrimary
                        }

                        MouseArea {
                            id: interactionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            property bool cornerTriggered: false

                            onClicked: cornerWindow.triggerCornerAction()

                            onEntered: {
                                cornerTriggered = false
                                if (ShellSettings.cornerOpenClickless)
                                    cornerWindow.triggerCornerAction()
                            }
                            onExited: cornerTriggered = false
                            onPositionChanged: (mouse) => {
                                if (!ShellSettings.cornerOpenClicklessCornerEnd
                                    || cornerTriggered)
                                    return
                                const verticalOffset = ShellSettings
                                    .cornerOpenClicklessCornerVerticalOffset
                                const correctX = (cornerWindow.isRight
                                        && mouse.x >= width - 2)
                                    || (cornerWindow.isLeft && mouse.x <= 2)
                                const correctY = (cornerWindow.isTop
                                        && mouse.y > verticalOffset)
                                    || (cornerWindow.isBottom
                                        && mouse.y < height - verticalOffset)
                                if (correctX && correctY) {
                                    cornerTriggered = true
                                    cornerWindow.triggerCornerAction()
                                }
                            }
                            onWheel: (wheel) => {
                                if (!ShellSettings.cornerOpenValueScroll)
                                    return
                                if (wheel.angleDelta.y === 0)
                                    return
                                wheel.accepted = true
                                cornerWindow.adjustCornerValue(
                                    wheel.angleDelta.y > 0)
                            }
                        }
                    }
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
