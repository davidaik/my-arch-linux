import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Panel host for the bar (SHELL-2, SHELL-3, D-21, Phase 7, D-126, D-172).
// Standard popup behaviour — only one panel open at a time, closes on Esc, on
// clicking outside or the close button, never steals keyboard focus (except
// the Wi-Fi password prompt, which sets ShellState.panelKeyboardFocus —
// WIFI-3/D-127).
//
// Two geometries:
//   - control center (dots-hyprland `ii` sidebarRight, D-172): a full-height
//     right sidebar — window 460 px right-anchored, surface inset by the 5 px
//     hyprland gap (top/bottom/right) plus the 10 px elevation margin (445 px
//     wide), 19 px radius, layer 0 with a 1 px border, no header
//   - Wi-Fi, Bluetooth, audio and display: anchored popups below the bar
//     (D-126), header row + body
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.panel !== ""
        && ShellState.panel !== "notifications"
    readonly property string panelName: ShellState.panel
    readonly property bool isControl: panelName === "control"

    function titleFor(name) {
        switch (name) {
        case "control": return "Control center"
        case "wifi": return "Wi-Fi"
        case "bluetooth": return "Bluetooth"
        case "audio": return "Audio"
        case "display": return "Display"
        case "tray": return "System tray"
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
        case "tray": return "expand_more"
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
        case "tray": return trayOverflowComponent
        default: return null
        }
    }

    Component { id: controlCenterComponent; ControlCenter {} }
    Component { id: wifiComponent; WifiMenu {} }
    Component { id: bluetoothComponent; BluetoothMenu {} }
    Component { id: audioComponent; AudioMenu {} }
    Component { id: displayComponent; DisplayMenu {} }
    Component { id: trayOverflowComponent; TrayOverflow { hostWindow: root } }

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

    // Bar placement (SETTINGS-2, D-195): the anchored popups open on the inner
    // side of whichever screen edge the bar sits on.
    readonly property string barPosition: ShellState.barPosition
    readonly property bool barVertical: Tokens.barIsVertical(barPosition)
    readonly property bool barBottom: barPosition === Tokens.barPositionBottom
    readonly property bool barRight: barPosition === Tokens.barPositionRight
    readonly property real barZone: Tokens.barExclusiveZone(ShellState.barStyle)

    // Anchored popup geometry (Wi-Fi, Bluetooth, audio, display).
    readonly property real panelWidth: Math.min(Tokens.popupWidth, width - Tokens.gapHuge * 2)
    readonly property real panelX: {
        const sw = width
        if (barVertical) {
            if (barRight)
                return Math.max(Tokens.gapMedium, sw - panelWidth - barZone - Tokens.gapSmall)
            return barZone + Tokens.gapSmall
        }
        const ax = ShellState.panelAnchorX
        if (ax === undefined || ax < 0)
            return sw - panelWidth - Tokens.gapMedium
        return Math.max(Tokens.gapMedium, Math.min(sw - panelWidth - Tokens.gapMedium, ax - panelWidth / 2))
    }

    readonly property real bodyHeight: bodyLoader.item ? bodyLoader.item.implicitHeight : 0
    readonly property real panelHeight: Math.min(
        height - barZone * 2 - Tokens.gapHuge,
        headerRow.implicitHeight + Tokens.gapMedium * 2 + 1 + bodyHeight + Tokens.gapLarge * 2)
    readonly property real panelY: barBottom
        ? height - panelHeight - barZone - Tokens.gapSmall
        : barVertical ? Tokens.gapMedium : barZone + Tokens.gapSmall

    // Dots-hyprland right-sidebar control-center geometry (D-172). With the bar
    // on the right edge the sidebar leaves the bar strip free (D-195).
    readonly property real sidebarEdgeMargin: barRight
        ? barZone + Tokens.controlSidebarMargin : Tokens.controlSidebarMargin
    readonly property real sidebarSurfaceWidth: Math.min(Tokens.controlSidebarSurfaceWidth,
        width - sidebarEdgeMargin - Tokens.controlSidebarMargin)
    readonly property real sidebarX: width - sidebarSurfaceWidth - sidebarEdgeMargin
    readonly property real sidebarY: Tokens.controlSidebarMargin
    readonly property real sidebarHeight: height - Tokens.controlSidebarMargin * 2

    // Click-outside scrim; the panel never takes keyboard focus (SHELL-2,
    // D-123) — Esc closes through the global shortcut, not a focus grab.
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // --- Control center: dots-hyprland right sidebar (CC-1, D-172) ----------
    Rectangle {
        id: sidebar
        visible: root.isOpen && root.isControl
        x: root.sidebarX
        y: root.sidebarY
        width: root.sidebarSurfaceWidth
        height: root.sidebarHeight
        radius: Tokens.controlSidebarRadius
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        MouseArea {
            anchors.fill: parent
        }

        Loader {
            id: sidebarLoader
            anchors.fill: parent
            active: root.isOpen && root.isControl
            sourceComponent: controlCenterComponent
            onLoaded: {
                item.width = Qt.binding(() => sidebarLoader.width)
                item.height = Qt.binding(() => sidebarLoader.height)
            }
        }
    }

    // --- Anchored menu panels: Wi-Fi, Bluetooth, audio, display -------------
    Rectangle {
        visible: root.isOpen && !root.isControl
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
                active: root.isOpen && !root.isControl
                sourceComponent: (root.isOpen && !root.isControl)
                    ? root.componentFor(root.panelName) : null
                onLoaded: {
                    item.width = Qt.binding(() => bodyLoader.width)
                    item.height = Qt.binding(() => item.implicitHeight)
                }
            }
        }
    }
}
