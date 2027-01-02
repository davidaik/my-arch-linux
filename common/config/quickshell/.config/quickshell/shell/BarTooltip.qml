import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Tooltip of a bar item, shown while the item is hovered (D-344, D-348): a header
// card with the rows of the caller below it. Used by BatteryTooltip and
// NetworkTooltip. Window and placement follow the dots-hyprland StyledPopup, the
// look follows the Wi-Fi and Bluetooth panels (D-340). It never takes keyboard
// focus and is masked to the card.
//
// The window must stay as small as the card: Hyprland's popin animation scales
// the whole window around its centre, so in a full-screen window the card also
// moves across the screen (D-344).
PanelWindow {
    id: root

    property bool open: false
    property var tooltipScreen: null
    // Centre of the hovered item in bar window coordinates.
    property real anchorX: 0
    property real anchorY: 0

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    // Primary colour for the header badge.
    property bool highlighted: false
    default property alias content: cardColumn.data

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

    screen: tooltipScreen ? tooltipScreen : ShellState.activeScreen
    visible: open
    anchors {
        top: root.barVertical || root.barPosition === Tokens.barPositionTop
        bottom: root.barPosition === Tokens.barPositionBottom
        left: !root.barVertical || root.barPosition === Tokens.barPositionLeft
        right: root.barPosition === Tokens.barPositionRight
    }
    margins {
        top: !root.barVertical ? root.barZone
            : root.offsetAlongBar(root.anchorY,
                root.implicitHeight, root.screen ? root.screen.height : 0)
        bottom: root.barZone
        left: root.barVertical ? root.barZone
            : root.offsetAlongBar(root.anchorX,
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
                        implicitSize: Tokens.barTooltipBadgeSize
                        shape: MaterialShape.Shape.Cookie9Sided
                        color: root.highlighted
                            ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: root.icon
                            size: Tokens.controlSystemIconSize
                            fill: 1
                            color: root.highlighted ? Theme.c.colOnPrimary
                                : Theme.c.colOnSecondaryContainer
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: root.title
                            color: Theme.c.colOnSurface
                            font.family: Tokens.fontTitle
                            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: root.subtitle
                            color: Theme.c.colOnSurfaceVariant
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        }
                    }
                }
            }
        }
    }
}
