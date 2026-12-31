import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Bar resource rings (BAR-6, D-170 — dots-hyprland Resources/Resource):
// memory, swap and CPU as 20 px circular progress rings (2 px line) with the
// 16 px Material Symbols icons memory / swap_horiz / planner_review and the
// 15 px usage number, refreshed from /proc/stat and /proc/meminfo at the
// Settings → Services → Resources polling interval (dots
// resources.updateInterval, default 3000 ms — D-212).
Item {
    id: root

    property real cpuUsage: 0
    property real ramUsage: 0
    property real swapUsage: 0
    property real lastTotal: 0
    property real lastIdle: 0

    implicitWidth: rowLayout.implicitWidth + Tokens.barResourceMargin * 2
    implicitHeight: Tokens.barHeight

    function parse(text) {
        var line = String(text || "").split("\n")[0]
        var parts = line.split("|")
        if (parts.length < 3)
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
            if (memTotal > 0)
                root.ramUsage = Math.max(0, Math.min(1, (memTotal - memAvail) / memTotal))
        }

        var swap = parts[2].trim().split(/\s+/)
        if (swap.length >= 2) {
            var swapTotal = parseFloat(swap[0])
            var swapFree = parseFloat(swap[1])
            root.swapUsage = swapTotal > 0
                ? Math.max(0, Math.min(1, (swapTotal - swapFree) / swapTotal)) : 0
        }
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
        command: ["sh", "-c", "s=$(head -n1 /proc/stat); m=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf \"%s %s\", t, a}' /proc/meminfo); w=$(awk '/SwapTotal/{t=$2} /SwapFree/{f=$2} END{printf \"%s %s\", t, f}' /proc/meminfo); printf '%s|%s|%s\\n' \"$s\" \"$m\" \"$w\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(this.text)
        }
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.leftMargin: Tokens.barResourceMargin
        anchors.rightMargin: Tokens.barResourceMargin
        spacing: 0

        ResourceEntry {
            iconName: "memory"
            usage: root.ramUsage
            warnAt: Tokens.barResourceMemWarn
        }
        ResourceEntry {
            iconName: "swap_horiz"
            usage: root.swapUsage
            warnAt: Tokens.barResourceSwapWarn
            Layout.leftMargin: Tokens.barResourceItemGap
        }
        ResourceEntry {
            iconName: "planner_review"
            usage: root.cpuUsage
            warnAt: Tokens.barResourceCpuWarn
            Layout.leftMargin: Tokens.barResourceItemGap
        }
    }
}
