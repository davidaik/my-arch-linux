import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Battery tooltip (BAR-11, POWER-4, D-178, D-344), shown while the bar's battery
// indicator (BatteryProfile) is hovered. Window and placement follow the
// dots-hyprland StyledPopup, the look follows the Wi-Fi and Bluetooth panels
// (D-340). It never takes keyboard focus and is masked to the card.
//
// The window must stay as small as the card: Hyprland's popin animation scales
// the whole window around its centre, so in a full-screen window the card also
// moves across the screen (D-344).
PanelWindow {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery
        && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    readonly property int chargeState: hasBattery ? battery.state
        : UPowerDeviceState.Unknown
    readonly property bool isCharging: chargeState === UPowerDeviceState.Charging
    readonly property bool isFullyCharged: chargeState
        === UPowerDeviceState.FullyCharged
    // Dots Battery.energyRate/changeRate (W) and timeToEmpty/timeToFull (s).
    readonly property real power: hasBattery && battery.ready
        ? Math.abs(battery.changeRate) : 0
    readonly property real timeValue: hasBattery && battery.ready
        ? (isCharging ? battery.timeToFull : battery.timeToEmpty) : 0
    readonly property bool showTime: hasBattery && battery.ready
        && !(isFullyCharged || timeValue <= 0 || power <= 0.01)
    readonly property bool showPower: hasBattery && battery.ready
        && !isFullyCharged && power > 0
    // Dots Battery.health: the first laptop battery that supports health;
    // healthPercentage may be a 0…1 fraction or already a percentage.
    readonly property real health: {
        if (!hasBattery)
            return 0
        const devices = UPower.devices.values
        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i]
            if (dev.isLaptopBattery && dev.healthSupported) {
                const h = dev.healthPercentage
                if (h === 0)
                    return 0.01
                if (h < 1)
                    return h * 100
                return h
            }
        }
        return 0
    }

    readonly property bool showHealth: health > 0

    function formatTime(seconds) {
        const h = Math.floor(seconds / 3600)
        const m = Math.floor((seconds % 3600) / 60)
        if (h > 0)
            return h + "h, " + m + "m"
        return m + "m"
    }

    function stateText() {
        if (isFullyCharged)
            return "Fully charged"
        if (isCharging)
            return "Charging"
        return UPower.onBattery ? "On battery" : "Plugged in, not charging"
    }

    // Space around the card for its shadow.
    readonly property real shadowMargin: Tokens.elevationMargin
    readonly property string barPosition: ShellState.barPosition
    readonly property bool barVertical: Tokens.barIsVertical(barPosition)
    readonly property real barZone: Tokens.barExclusiveZone(
        ShellState.barStyle, ShellState.barCompact)

    // Window offset along the bar: the card is centred on the indicator and
    // stays gapMedium away from the screen edges.
    function offsetAlongBar(anchor, size, available) {
        const gap = Tokens.gapMedium - shadowMargin
        return Math.round(Math.max(gap,
            Math.min(available - size - gap, anchor - size / 2)))
    }

    screen: ShellState.batteryTooltipScreen
        ? ShellState.batteryTooltipScreen : ShellState.activeScreen
    visible: ShellState.batteryTooltipOpen && hasBattery
    anchors {
        top: root.barVertical || root.barPosition === Tokens.barPositionTop
        bottom: root.barPosition === Tokens.barPositionBottom
        left: !root.barVertical || root.barPosition === Tokens.barPositionLeft
        right: root.barPosition === Tokens.barPositionRight
    }
    margins {
        top: !root.barVertical ? root.barZone
            : root.offsetAlongBar(ShellState.batteryTooltipAnchorY,
                root.implicitHeight, root.screen ? root.screen.height : 0)
        bottom: root.barZone
        left: root.barVertical ? root.barZone
            : root.offsetAlongBar(ShellState.batteryTooltipAnchorX,
                root.implicitWidth, root.screen ? root.screen.width : 0)
        right: root.barZone
    }
    implicitWidth: card.implicitWidth + shadowMargin * 2
    implicitHeight: card.implicitHeight + shadowMargin * 2
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-popup"
    // Blurs the card only, not its shadow (D-320).
    BackgroundEffect.blurRegion: Region {
        item: card
        radius: Tokens.controlPanelRadius
    }
    mask: Region {
        item: card
    }

    StyledRectangularShadow {
        target: card
    }

    Rectangle {
        id: card

        anchors.fill: parent
        anchors.margins: root.shadowMargin
        implicitWidth: cardColumn.implicitWidth + Tokens.controlPanelPadding * 2
        implicitHeight: cardColumn.implicitHeight + Tokens.controlPanelPadding * 2
        radius: Tokens.controlPanelRadius
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border

        ColumnLayout {
            id: cardColumn
            anchors.fill: parent
            anchors.margins: Tokens.controlPanelPadding
            spacing: Tokens.controlPanelGap

            // Text never sits on layer 0 itself (see PanelBody).
            Rectangle {
                Layout.fillWidth: true
                implicitWidth: header.implicitWidth + Tokens.panelRowPadX * 2
                implicitHeight: header.implicitHeight + Tokens.panelRowPadY * 2
                radius: Tokens.settingsGroupRadius
                color: Theme.c.colLayer3Base

                RowLayout {
                    id: header
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.panelRowPadX
                    anchors.rightMargin: Tokens.panelRowPadX
                    spacing: Tokens.panelRowGap

                    MaterialShape {
                        implicitSize: Tokens.batteryTooltipBadgeSize
                        shape: MaterialShape.Shape.Cookie9Sided
                        color: root.isCharging
                            ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: root.isCharging ? "bolt" : "battery_android_full"
                            size: Tokens.controlSystemIconSize
                            fill: 1
                            color: root.isCharging ? Theme.c.colOnPrimary
                                : Theme.c.colOnSecondaryContainer
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: "Battery"
                            color: Theme.c.colOnSurface
                            font.family: Tokens.fontTitle
                            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: root.stateText()
                            color: Theme.c.colOnSurfaceVariant
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        }
                    }
                }
            }

            // Joined rows; the group is hidden when there is nothing to show.
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.showTime || root.showPower || root.showHealth
                spacing: Tokens.settingsGroupGap

                ValueRow {
                    visible: root.showTime
                    first: true
                    last: !root.showPower && !root.showHealth
                    rowIcon: "schedule"
                    rowLabel: root.isCharging ? "Time to full" : "Time to empty"
                    rowValue: root.formatTime(root.timeValue)
                }
                ValueRow {
                    visible: root.showPower
                    first: !root.showTime
                    last: !root.showHealth
                    rowIcon: "bolt"
                    rowLabel: root.isCharging ? "Charging" : "Discharging"
                    rowValue: root.power.toFixed(2) + " W"
                }
                ValueRow {
                    visible: root.showHealth
                    first: !root.showTime && !root.showPower
                    last: true
                    rowIcon: "heart_check"
                    rowLabel: "Health"
                    rowValue: root.health.toFixed(1) + "%"
                }
            }
        }
    }

    component ValueRow: Rectangle {
        id: row

        property string rowIcon: ""
        property string rowLabel: ""
        property string rowValue: ""
        property bool first: false
        property bool last: false

        Layout.fillWidth: true
        implicitWidth: rowContent.implicitWidth + Tokens.panelRowPadX * 2
        implicitHeight: Math.max(Tokens.batteryTooltipRowHeight,
            rowContent.implicitHeight + Tokens.gapSmall * 2)
        topLeftRadius: first ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
        bottomRightRadius: bottomLeftRadius
        color: Theme.c.colLayer3Base

        RowLayout {
            id: rowContent
            anchors.fill: parent
            anchors.leftMargin: Tokens.panelRowPadX
            anchors.rightMargin: Tokens.panelRowPadX
            spacing: Tokens.controlPanelGap

            Icon {
                name: row.rowIcon
                size: Tokens.fontSizeLarger
                color: Theme.c.colOnSurfaceVariant
            }
            StyledText {
                text: row.rowLabel
                color: Theme.c.colOnSurfaceVariant
            }
            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.gapLarge
                horizontalAlignment: Text.AlignRight
                text: row.rowValue
                color: Theme.c.colOnSurface
                font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
            }
        }
    }
}
