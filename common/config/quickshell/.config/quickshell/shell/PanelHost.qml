import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Anchored panel host for the bar buttons (SHELL-2, SHELL-3, D-21, Phase 7,
// D-126). Provides the standard popup behaviour — anchored under the clicked
// bar button, only one panel open at a time, closes on Esc, outside click or
// the close button, never steals keyboard focus (except the Wi-Fi password
// prompt, which sets ShellState.panelKeyboardFocus — WIFI-3/D-127) — and
// hosts the Phase 7 panel bodies: control center, Wi-Fi, Bluetooth, audio and
// display (CC, WIFI, BT, AUDIO, DISP).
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

    function componentFor(name) {
        switch (name) {
        case "control": return controlCenterComponent
        case "wifi": return wifiComponent
        case "bluetooth": return bluetoothComponent
        case "audio": return audioComponent
        case "display": return displayComponent
        default: return null
        }
    }

    Component { id: controlCenterComponent; ControlCenter {} }
    Component { id: wifiComponent; WifiMenu {} }
    Component { id: bluetoothComponent; BluetoothMenu {} }
    Component { id: audioComponent; AudioMenu {} }
    Component { id: displayComponent; DisplayMenu {} }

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
    // Panels never take keyboard focus (SHELL-2); the Wi-Fi password prompt is
    // the deliberate exception while it is shown (WIFI-3, D-127).
    WlrLayershell.keyboardFocus: (isOpen && ShellState.panelKeyboardFocus)
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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

    readonly property real bodyHeight: bodyLoader.item ? bodyLoader.item.implicitHeight : 0
    readonly property real panelHeight: Math.min(
        height - panelY - Tokens.gapHuge,
        headerRow.implicitHeight + Tokens.gapMedium * 2 + 1 + bodyHeight + Tokens.gapLarge * 2)

    // Click-outside scrim; the panel never takes keyboard focus (SHELL-2,
    // D-123) — Esc closes through the global shortcut, not a focus grab.
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Rectangle {
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: root.panelHeight
        radius: Tokens.radiusNormal
        color: Theme.c.colLayer1
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer1Border
        clip: true

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.gapLarge
            spacing: Tokens.gapMedium

            RowLayout {
                id: headerRow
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
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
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

            Loader {
                id: bodyLoader
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                active: root.isOpen
                sourceComponent: root.isOpen ? root.componentFor(root.panelName) : null
                onLoaded: {
                    item.width = Qt.binding(() => bodyLoader.width)
                    item.height = Qt.binding(() => item.implicitHeight)
                }
            }
        }
    }
}
