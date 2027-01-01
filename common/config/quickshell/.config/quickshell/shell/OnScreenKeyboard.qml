import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// On-screen keyboard — dots-hyprland `OnScreenKeyboard` (D-227, CC-2).
// A bottom-anchored overlay layer (`quickshell:osk`) with the layout rows and
// a pin / hide button pair; keys are sent by Ydotool. Toggled by the Virtual
// Keyboard quick toggle, the `osk` IPC (open/close/toggle) and the
// `oskToggle` / `oskOpen` / `oskClose` global shortcuts.
Scope {
    id: root

    property bool pinned: ShellSettings.oskPinnedOnStartup

    component OskControlButton: GroupButton {
        baseWidth: Tokens.controlSystemButtonSize
        baseHeight: Tokens.controlSystemButtonSize
        clickedWidth: baseWidth
        clickedHeight: baseHeight + Tokens.gapMedium
        buttonRadius: Tokens.radiusNormal
    }

    Loader {
        id: oskLoader
        active: ShellState.oskOpen
        onActiveChanged: {
            if (oskLoader.active) {
                // Re-probe ydotool/ydotoold on every open (D-228): the daemon
                // may have been started or fixed since the shell started.
                Ydotool.refresh()
            } else {
                Ydotool.releaseAllKeys()
            }
        }

        sourceComponent: PanelWindow {
            id: oskRoot
            visible: oskLoader.active && !ShellState.screenLocked

            anchors {
                bottom: true
                left: true
                right: true
            }

            function hide() {
                ShellState.oskOpen = false
            }

            exclusiveZone: root.pinned
                ? Math.max(0, implicitHeight - Tokens.barOuterGap) : 0
            implicitWidth: oskBackground.width + Tokens.elevationMargin * 2
            implicitHeight: oskBackground.height + Tokens.elevationMargin * 2
            WlrLayershell.namespace: "quickshell:osk"
            WlrLayershell.layer: WlrLayer.Overlay
            color: "transparent"

            mask: Region {
                item: oskBackground
            }

            Component.onCompleted: GlobalFocusGrab.addPersistent(oskRoot)
            Component.onDestruction: GlobalFocusGrab.removePersistent(oskRoot)

            StyledRectangularShadow {
                target: oskBackground
            }
            Rectangle {
                id: oskBackground
                anchors.centerIn: parent
                color: Theme.c.colLayer0NoBlur
                radius: Tokens.controlSidebarRadius
                border.width: Tokens.borderWidth
                border.color: Theme.c.colLayer0Border
                property real padding: Tokens.controlSidebarGap
                implicitWidth: oskRowLayout.implicitWidth + padding * 2
                implicitHeight: oskRowLayout.implicitHeight + padding * 2

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape)
                        oskRoot.hide()
                }

                RowLayout {
                    id: oskRowLayout
                    anchors.centerIn: parent
                    spacing: Tokens.gapSmall

                    VerticalButtonGroup {
                        OskControlButton {
                            toggled: root.pinned
                            downAction: () => root.pinned = !root.pinned
                            contentItem: MaterialSymbol {
                                horizontalAlignment: Text.AlignHCenter
                                text: "keep"
                                iconSize: Tokens.fontSizeLarger
                                color: root.pinned ? Theme.c.m3onPrimary
                                    : Theme.c.colOnLayer0
                            }
                        }
                        OskControlButton {
                            onClicked: oskRoot.hide()
                            contentItem: MaterialSymbol {
                                horizontalAlignment: Text.AlignHCenter
                                text: "keyboard_hide"
                                iconSize: Tokens.fontSizeLarger
                                color: Theme.c.colOnLayer0
                            }
                        }
                    }

                    Rectangle {
                        Layout.topMargin: Tokens.controlBottomGroupDialogPad
                        Layout.bottomMargin: Tokens.controlBottomGroupDialogPad
                        Layout.fillHeight: true
                        implicitWidth: 1
                        color: Theme.c.colOutlineVariant
                    }

                    OskContent {
                        Layout.fillWidth: true
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "osk"

        function toggle(): void {
            ShellState.oskOpen = !ShellState.oskOpen
        }

        function close(): void {
            ShellState.oskOpen = false
        }

        function open(): void {
            ShellState.oskOpen = true
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "oskToggle"
        description: "Toggles the on-screen keyboard"
        onPressed: ShellState.oskOpen = !ShellState.oskOpen
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "oskOpen"
        description: "Opens the on-screen keyboard"
        onPressed: ShellState.oskOpen = true
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "oskClose"
        description: "Closes the on-screen keyboard"
        onPressed: ShellState.oskOpen = false
    }
}
