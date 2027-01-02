pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// App launcher (LAUNCH-1…12, SHELL-2): an overlay on the active monitor, opened
// by Super+Space through the shell IPC. Closes on Esc, a click outside or after
// launching. LauncherModel.qml has the results, selection and actions;
// Settings > Interface > App launcher chooses the style that draws them:
// LauncherShelf.qml or LauncherStage.qml (D-354).
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "launcher"

    screen: ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-launcher"

    LauncherModel {
        id: launcherModel
        active: root.isOpen
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeOverlay()
    }

    Loader {
        id: view
        anchors.fill: parent
        sourceComponent: launcherModel.style === "stage" ? stage : shelf
        onLoaded: launcherModel.view = item

        Component {
            id: shelf
            LauncherShelf { launcher: launcherModel }
        }
        Component {
            id: stage
            LauncherStage { launcher: launcherModel }
        }
    }

    // --- App menu (LAUNCH-10, D-353) -----------------------------------------

    MouseArea {
        id: menuLayer
        anchors.fill: parent
        visible: launcherModel.menuEntry !== null
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onPressed: launcherModel.menuEntry = null
        onWheel: launcherModel.menuEntry = null

        StyledRectangularShadow {
            target: menu
        }
        Rectangle {
            id: menu
            x: Math.max(Tokens.gapMedium, Math.min(launcherModel.menuPos.x,
                menuLayer.width - width - Tokens.gapMedium))
            y: Math.max(Tokens.gapMedium, Math.min(launcherModel.menuPos.y,
                menuLayer.height - height - Tokens.gapMedium))
            width: Tokens.launcherMenuWidth
            height: menuColumn.implicitHeight + Tokens.gapSmall * 2
            radius: Tokens.radiusNormal
            color: Theme.c.m3surfaceContainerHigh

            Column {
                id: menuColumn
                x: Tokens.gapSmall
                y: Tokens.gapSmall
                width: parent.width - Tokens.gapSmall * 2

                Repeater {
                    model: launcherModel.menuRows

                    DockMenuItem {
                        required property var modelData
                        required property int index

                        width: menuColumn.width
                        icon: modelData.icon
                        title: modelData.title
                        selected: launcherModel.menuIndex === index
                        onHoveredChanged: if (hovered) launcherModel.menuIndex = index
                        onClicked: launcherModel.runMenuRow(index)
                    }
                }
            }
        }
    }
}
