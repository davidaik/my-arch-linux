import QtQuick
import QtQuick.Layouts
import "shared/Tokens.js" as Tokens

// Network tooltip (BAR-6, D-348), shown while the network speed in the bar
// (Stats) is hovered: both speeds and the totals the kernel has counted since
// startup. The values come from the hovered Stats item.
BarTooltip {
    id: root

    readonly property var stats: ShellState.networkTooltipStats

    open: ShellState.networkTooltipOpen && stats !== null
    tooltipScreen: ShellState.networkTooltipScreen
    anchorX: ShellState.networkTooltipAnchorX
    anchorY: ShellState.networkTooltipAnchorY
    icon: "swap_vert"
    title: "Network"
    subtitle: "Totals since startup"

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Tokens.settingsGroupGap

        BarTooltipRow {
            first: true
            rowIcon: "arrow_downward"
            rowLabel: "Download"
            rowValue: root.stats ? root.stats.formatSpeed(root.stats.downloadSpeed) : ""
        }
        BarTooltipRow {
            rowIcon: "arrow_upward"
            rowLabel: "Upload"
            rowValue: root.stats ? root.stats.formatSpeed(root.stats.uploadSpeed) : ""
        }
        BarTooltipRow {
            rowIcon: "download"
            rowLabel: "Total downloaded"
            rowValue: root.stats ? root.stats.formatBytes(root.stats.lastRxBytes) : ""
        }
        BarTooltipRow {
            last: true
            rowIcon: "upload"
            rowLabel: "Total uploaded"
            rowValue: root.stats ? root.stats.formatBytes(root.stats.lastTxBytes) : ""
        }
    }
}
