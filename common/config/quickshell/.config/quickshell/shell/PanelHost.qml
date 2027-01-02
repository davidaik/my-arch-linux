import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Panel host for the bar (SHELL-2, SHELL-3, D-21, Phase 7, D-126, D-204).
// Standard popup behaviour — only one panel open at a time, closes on Esc, on
// clicking outside or the close button, never steals keyboard focus (except
// the Wi-Fi password prompt, which sets ShellState.panelKeyboardFocus —
// WIFI-3/D-127).
//
// Hosts the Wi-Fi, Bluetooth, audio and tray-anchored popups below the
// bar (D-126). Wi-Fi and Bluetooth draw their own header (PanelBody, D-340);
// audio and the tray get a header row above the body. The control center is no longer hosted here:
// since D-204 it is the dedicated dots-hyprland `ii` sidebarRight window
// (`SidebarRight.qml`, namespace `quickshell:sidebarRight`).
PanelWindow {
    id: root

    // Copied from ShellState when one of these panels opens, so the last one
    // keeps its content and place until it has closed (D-357).
    property bool isOpen: false
    property string panelName: ""
    property real anchorX: 0
    property var hostScreen: null

    Connections {
        target: ShellState
        function onPanelChanged() {
            const name = ShellState.panel
            const hosted = name !== "" && name !== "notifications" && name !== "control"
            if (hosted) {
                root.hostScreen = ShellState.panelScreen
                root.anchorX = ShellState.panelAnchorX
                root.panelName = name
            }
            root.isOpen = hosted
        }
    }
    // Out of the bar item and back into it (D-357).
    readonly property rect drawn: motion.drawn(panel.x, panel.y, panel.width, panel.height)
    readonly property point travel: {
        const t = Tokens.barTravel(barPosition, Tokens.panelTravel)
        return Qt.point(t.x, t.y)
    }
    SurfaceMotion {
        id: motion
        open: root.isOpen
        travel: root.travel
        pivot: root.barVertical
            ? Qt.point(root.barRight ? panel.x + panel.width : panel.x, panel.y)
            : Qt.point(root.anchorX < 0 ? panel.x + panel.width
                : Math.max(panel.x, Math.min(panel.x + panel.width, root.anchorX)),
                root.barBottom ? panel.y + panel.height : panel.y)
    }
    HyprlandWindow.opacity: motion.fade
    // Clicks pass through while it closes.
    mask: isOpen ? null : noInput
    Region { id: noInput }

    function titleFor(name) {
        switch (name) {
        case "wifi": return "Wi-Fi"
        case "bluetooth": return "Bluetooth"
        case "audio": return "Audio"
        case "tray": return "System tray"
        default: return "Panel"
        }
    }

    function iconFor(name) {
        switch (name) {
        case "wifi": return "wifi"
        case "bluetooth": return "bluetooth"
        case "audio": return "volume_up"
        case "tray": return "expand_more"
        default: return "widgets"
        }
    }

    function componentFor(name) {
        switch (name) {
        case "wifi": return wifiComponent
        case "bluetooth": return bluetoothComponent
        case "audio": return audioComponent
        case "tray": return trayOverflowComponent
        default: return null
        }
    }


    Component { id: wifiComponent; WifiMenu {} }
    Component { id: bluetoothComponent; BluetoothMenu {} }
    Component { id: audioComponent; AudioMenu {} }
    Component { id: trayOverflowComponent; TrayOverflow { hostWindow: root } }

    screen: hostScreen || ShellState.activeScreen
    visible: motion.shown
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
    // Blurs the panel only, not its shadow (D-320, D-340).
    BackgroundEffect.blurRegion: Region {
        x: root.drawn.x
        y: root.drawn.y
        width: root.drawn.width
        height: root.drawn.height
        radius: Math.round(Tokens.controlPanelRadius * motion.scale)
    }

    // Bar placement (SETTINGS-2, D-195): the anchored popups open on the inner
    // side of whichever screen edge the bar sits on.
    readonly property string barPosition: ShellState.barPosition
    readonly property bool barVertical: Tokens.barIsVertical(barPosition)
    readonly property bool barBottom: barPosition === Tokens.barPositionBottom
    readonly property bool barRight: barPosition === Tokens.barPositionRight
    readonly property real barZone: Tokens.barExclusiveZone(ShellState.barStyle, ShellState.barCompact)

    // Anchored popup geometry (Wi-Fi, Bluetooth, audio).
    readonly property real panelWidth: Math.min(Tokens.popupWidth, width - Tokens.gapHuge * 2)
    readonly property real panelX: {
        const sw = width
        if (barVertical) {
            if (barRight)
                return Math.max(Tokens.gapMedium, sw - panelWidth - barZone - Tokens.gapSmall)
            return barZone + Tokens.gapSmall
        }
        const ax = anchorX
        if (ax < 0)
            return sw - panelWidth - Tokens.gapMedium
        return Math.max(Tokens.gapMedium, Math.min(sw - panelWidth - Tokens.gapMedium, ax - panelWidth / 2))
    }

    readonly property real bodyHeight: bodyLoader.item ? bodyLoader.item.implicitHeight : 0
    readonly property bool ownHeader: panelName === "wifi" || panelName === "bluetooth"
    readonly property real panelPadding: ownHeader ? Tokens.controlPanelPadding : Tokens.gapLarge
    readonly property real maxPanelHeight: Math.min(
        ownHeader ? Tokens.panelMaxHeight : height, height - barZone * 2 - Tokens.gapHuge)
    readonly property real panelHeight: Math.min(maxPanelHeight, bodyHeight + panelPadding * 2
        + (ownHeader ? 0 : headerRow.implicitHeight + Tokens.gapMedium * 2 + 1))
    readonly property real panelY: barBottom
        ? height - panelHeight - barZone - Tokens.gapSmall
        : barVertical ? Tokens.gapMedium : barZone + Tokens.gapSmall

    // Click-outside scrim; the panel never takes keyboard focus (SHELL-2,
    // D-123) — Esc closes through the global shortcut, not a focus grab.
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // --- Anchored menu panels: Wi-Fi, Bluetooth, audio -------------
    MovingItem {
        anchors.fill: parent
        motion: motion

        StyledRectangularShadow {
            target: panel
        }

        Rectangle {
            id: panel
            x: root.panelX
            y: root.panelY
            width: root.panelWidth
            height: root.panelHeight
            radius: Tokens.controlPanelRadius
            // Layer 0 follows the transparency amount (D-320); layer 1 is an
            // overlay colour that is 90% transparent on its own.
            color: Theme.c.colLayer0
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border
            clip: true

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.panelPadding
                spacing: Tokens.gapMedium

                RowLayout {
                    id: headerRow
                    visible: !root.ownHeader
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
                    visible: !root.ownHeader
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.c.colOutlineVariant
                }

                Loader {
                    id: bodyLoader
                    Layout.fillWidth: true
                    Layout.preferredHeight: item ? item.implicitHeight : 0
                    active: motion.shown
                    sourceComponent: root.componentFor(root.panelName)
                    onLoaded: {
                        item.width = Qt.binding(() => bodyLoader.width)
                        item.height = Qt.binding(() => item.implicitHeight)
                        if (root.ownHeader)
                            item.maxHeight = Qt.binding(() =>
                                root.maxPanelHeight - root.panelPadding * 2)
                    }
                }
            }
        }
    }
}
