import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../shared"
import "../shared/Tokens.js" as Tokens

// Anchored panel shell for the bar buttons (SHELL-2, SHELL-3, D-21). Phase 6
// provides the standard popup behaviour — anchored to the clicked bar button,
// only one open at a time, closes on Esc, outside click or the button again,
// never steals keyboard focus — and the Phase 7 panels replace the placeholder
// content: control center (CC), Wi-Fi, Bluetooth, audio and display menus.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.panel !== ""
        && ShellState.panel !== "notifications"
    readonly property string panelName: ShellState.panel

    function titleFor(name) {
        switch (name) {
        case "control": return "Control center"
        case "wifi": return "Wi-Fi"
        case "bluetooth": return "Bluetooth"
        case "audio": return "Audio"
        case "display": return "Display"
        default: return "Panel"
        }
    }

    function iconFor(name) {
        switch (name) {
        case "control": return "tune"
        case "wifi": return "wifi"
        case "bluetooth": return "bluetooth"
        case "audio": return "volume_up"
        case "display": return "monitor"
        default: return "widgets"
        }
    }

    screen: ShellState.panelScreen || ShellState.activeScreen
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
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-panel"

    readonly property real panelWidth: Math.min(Tokens.popupWidth, width - Tokens.gapHuge * 2)
    readonly property real panelX: {
        var sw = width
        var ax = ShellState.panelAnchorX
        if (ax === undefined || ax < 0)
            return sw - panelWidth - Tokens.gapMedium
        return Math.max(Tokens.gapMedium, Math.min(sw - panelWidth - Tokens.gapMedium, ax - panelWidth / 2))
    }
    readonly property real panelY: ShellState.barFloating
        ? Tokens.barTotalHeight + Tokens.gapSmall
        : Tokens.barHeight + Tokens.gapSmall

    HyprlandFocusGrab {
        active: root.isOpen
        windows: [root]
        onCleared: ShellState.closePanel()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Rectangle {
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: content.implicitHeight + Tokens.gapLarge * 2
        radius: Tokens.radiusNormal
        color: Theme.c.colLayer1
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer1Border

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.gapMedium

                Icon {
                    name: root.iconFor(root.panelName)
                    size: Tokens.iconSizeLarge
                    color: Theme.c.colOnLayer1
                }

                Text {
                    Layout.fillWidth: true
                    text: root.titleFor(root.panelName)
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontTitle
                    font.pixelSize: Tokens.fontSizeLarge
                    font.weight: Tokens.weightTitle
                    textFormat: Text.PlainText
                }

                ShellButton {
                    compact: true
                    icon: "close"
                    onClicked: ShellState.closePanel()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.c.colOutlineVariant
            }

            Text {
                Layout.fillWidth: true
                text: root.titleFor(root.panelName) + " arrives in Phase 7 — the anchored popup shell is already wired (SHELL-2, D-21)."
                wrapMode: Text.Wrap
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Tokens.fontSizeSmallie
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }
    }
}
