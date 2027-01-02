import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Bar resources (BAR-6, D-170 — dots-hyprland Resources/Resource): the network
// speed (D-347), then CPU and memory as 20 px circular progress rings (2 px
// line) with the 16 px Material Symbols icons planner_review / memory and the
// 15 px usage number (type and spacing: D-349). Refreshed from /proc and /sys/class/net at the
// Settings → Services → Resources polling interval (dots
// resources.updateInterval, default 3000 ms — D-212).
Item {
    id: root

    // Bar screen, passed by Bar.qml so the tooltip opens on this monitor.
    property var screen: null

    property real cpuUsage: 0
    property real ramUsage: 0
    // kB, for the tooltip.
    property real memoryTotal: 0
    property real memoryAvailable: 0
    // Bytes per second.
    property real downloadSpeed: 0
    property real uploadSpeed: 0
    // The faster direction is the one shown (D-347); a tie keeps the last one.
    property bool showUpload: false
    property real lastTotal: 0
    property real lastIdle: 0
    property real lastRxBytes: -1
    property real lastTxBytes: -1
    property real lastNetTime: 0

    // The shown speed as ["5", "KB/s"]: the unit has its own style (D-349).
    readonly property var speedParts: formatSpeed(showUpload
        ? uploadSpeed : downloadSpeed).split(" ")

    implicitWidth: rowLayout.implicitWidth + Tokens.barResourceMargin * 2
    implicitHeight: Tokens.barHeight

    function parse(text) {
        var line = String(text || "").split("\n")[0]
        var parts = line.split("|")
        if (parts.length < 4)
            return

        // /proc/stat: cpu user nice system idle iowait irq softirq steal ...
        var stat = parts[0].trim().split(/\s+/)
        if (stat.length >= 5) {
            var total = 0
            var idle = 0
            for (var i = 1; i < stat.length && i <= 8; i++) {
                var v = parseFloat(stat[i])
                if (isNaN(v))
                    continue
                total += v
                if (i === 4 || i === 5)
                    idle += v
            }
            if (root.lastTotal > 0 && total > root.lastTotal) {
                var dTotal = total - root.lastTotal
                var dIdle = idle - root.lastIdle
                root.cpuUsage = Math.max(0, Math.min(1, 1 - dIdle / dTotal))
            }
            root.lastTotal = total
            root.lastIdle = idle
        }

        var mem = parts[1].trim().split(/\s+/)
        if (mem.length >= 2) {
            var memTotal = parseFloat(mem[0])
            var memAvail = parseFloat(mem[1])
            if (memTotal > 0) {
                root.memoryTotal = memTotal
                root.memoryAvailable = memAvail
                root.ramUsage = Math.max(0, Math.min(1, (memTotal - memAvail) / memTotal))
            }
        }

        // Average since the previous sample. The counters drop when an adapter
        // disappears or resets; that sample counts as 0.
        var rxBytes = parseFloat(parts[2])
        var txBytes = parseFloat(parts[3])
        var now = Date.now()
        if (!isNaN(rxBytes) && !isNaN(txBytes)) {
            if (root.lastRxBytes >= 0 && now > root.lastNetTime) {
                var seconds = (now - root.lastNetTime) / 1000
                root.downloadSpeed = Math.max(0, rxBytes - root.lastRxBytes) / seconds
                root.uploadSpeed = Math.max(0, txBytes - root.lastTxBytes) / seconds
                if (root.uploadSpeed !== root.downloadSpeed)
                    root.showUpload = root.uploadSpeed > root.downloadSpeed
            }
            root.lastRxBytes = rxBytes
            root.lastTxBytes = txBytes
            root.lastNetTime = now
        }
    }

    // "0 KB" … "999 KB", "1.0 MB" … "99.9 MB", "100 MB" …, then GB and TB.
    function formatBytes(bytes) {
        const units = ["KB", "MB", "GB", "TB"]
        let value = Math.max(0, bytes) / 1000
        let unit = 0
        while (value >= 999.5 && unit < units.length - 1) {
            value /= 1000
            unit++
        }
        const decimals = unit > 0 && value < 99.95 ? 1 : 0
        return value.toFixed(decimals) + " " + units[unit]
    }

    function formatSpeed(bytesPerSecond) {
        return formatBytes(bytesPerSecond) + "/s"
    }

    function refresh() {
        if (!statsProc.running)
            statsProc.running = true
    }

    Timer {
        // Settings → Services → Resources → Polling interval (ms), D-212.
        interval: Math.max(100, ShellSettings.resourcesUpdateInterval || 3000)
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: statsProc
        // Only adapters with a device: VPN and bridge traffic also passes
        // through one of them and would count twice.
        command: ["sh", "-c", "s=$(head -n1 /proc/stat); m=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf \"%s %s\", t, a}' /proc/meminfo); rx=0; tx=0; for d in /sys/class/net/*/device; do p=${d%/device}/statistics; { read -r r < \"$p/rx_bytes\" && read -r t < \"$p/tx_bytes\"; } 2>/dev/null && rx=$((rx + r)) && tx=$((tx + t)); done; printf '%s|%s|%s|%s\\n' \"$s\" \"$m\" \"$rx\" \"$tx\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(this.text)
        }
    }

    // Opens ResourceTooltip (D-348, D-358). One handler for the whole group: with
    // one per item the tooltip would start to close in the gaps between them.
    HoverHandler {
        id: hover

        readonly property string kind: {
            if (!hovered)
                return ""
            const x = point.position.x - rowLayout.x
            const half = Tokens.barResourceItemGap / 2
            return x >= memoryEntry.x - half ? "memory"
                : x >= cpuEntry.x - half ? "cpu" : "network"
        }

        onKindChanged: {
            if (kind === "") {
                ShellState.hideResourceTooltip()
                return
            }
            const item = kind === "memory" ? memoryEntry
                : kind === "cpu" ? cpuEntry : networkEntry
            ShellState.showResourceTooltip(kind,
                item.mapToItem(null, item.width / 2, item.height / 2),
                root.screen, root)
        }
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.leftMargin: Tokens.barResourceMargin
        anchors.rightMargin: Tokens.barResourceMargin
        spacing: 0

        // Network speed (D-347): both arrows cut out of a disc that looks like an
        // empty resource ring; the arrow of the shown direction is solid, the
        // other one dimmed. The disc never fills, because there is no maximum.
        // It comes first and the text takes only the width it needs, so the
        // rings stay in place.
        RowLayout {
            id: networkEntry
            spacing: 0
            Layout.fillHeight: true

            ClippedFilledCircularProgress {
                implicitSize: Tokens.barResourceSize
                lineWidth: Tokens.barResourceLineWidth
                value: 0
                // At 0 the progress path would still draw a line to the centre.
                colPrimary: "transparent"
                colSecondary: Tokens.withAlpha(Theme.c.colOnSecondaryContainer, 0.5)
                enableAnimation: false
                Layout.alignment: Qt.AlignVCenter

                // Only the opacity matters here: this is the mask of the disc.
                Item {
                    width: Tokens.barResourceSize
                    height: Tokens.barResourceSize

                    Row {
                        anchors.centerIn: parent
                        spacing: -Tokens.barNetworkArrowOverlap

                        Icon {
                            name: "arrow_upward_alt"
                            size: Tokens.barResourceIconSize
                            fill: 1
                            opacity: root.showUpload ? 1 : Tokens.barNetworkArrowDimmed
                        }
                        Icon {
                            name: "arrow_downward_alt"
                            size: Tokens.barResourceIconSize
                            fill: 1
                            opacity: root.showUpload ? Tokens.barNetworkArrowDimmed : 1
                        }
                    }
                }
            }
            // The width is animated (D-350). The text stays at the right end,
            // so only the disc and the edge of the pill move.
            Item {
                id: speedSlot
                clip: true
                implicitWidth: Math.ceil(speedRow.implicitWidth)
                implicitHeight: speedRow.implicitHeight
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Tokens.barResourceGap

                Behavior on implicitWidth {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationResize)
                        easing.type: Easing.OutCubic
                    }
                }

                Row {
                    id: speedRow
                    x: speedSlot.width - Math.ceil(implicitWidth)
                    spacing: Tokens.barResourceUnitGap

                    StyledText {
                        id: speedValue
                        text: root.speedParts[0]
                        color: Theme.c.colOnLayer1
                        // "1.0" is not digits only, so StyledText would use the
                        // main font.
                        font.family: Tokens.fontNumbers
                        font.pixelSize: Theme.fs(Tokens.barResourceNumberSize)
                        font.variableAxes: Tokens.barResourceNumberAxes
                        font.features: Tokens.barResourceNumberFeatures
                    }
                    // On the baseline of the value. Each offset is rounded on
                    // its own: a fractional y draws the unit 1 px too low.
                    StyledText {
                        y: Math.round(speedValue.baselineOffset)
                            - Math.round(baselineOffset)
                        text: root.speedParts[1]
                        color: Theme.c.colSubtext
                        font.pixelSize: Theme.fs(Tokens.barResourceUnitSize)
                    }
                }
            }
        }

        // RAM is last: it rarely changes its number of digits, so it needs no
        // reserved width and the pill ends right after it (D-349).
        ResourceEntry {
            id: cpuEntry
            iconName: "planner_review"
            usage: root.cpuUsage
            warnAt: Tokens.barResourceCpuWarn
            reservedText: "00"
            Layout.leftMargin: Tokens.barResourceItemGap
        }
        ResourceEntry {
            id: memoryEntry
            iconName: "memory"
            usage: root.ramUsage
            warnAt: Tokens.barResourceMemWarn
            Layout.leftMargin: Tokens.barResourceItemGap
        }
    }
}
