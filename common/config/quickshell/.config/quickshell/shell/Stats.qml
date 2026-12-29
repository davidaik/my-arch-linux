import QtQuick
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Compact CPU / RAM / GPU stats (BAR-6): refreshed about once per second with
// negligible load (one tiny shell read of /proc/stat, /proc/meminfo and the
// Intel i915 gpu_busy_percent when the kernel exposes it).
Item {
    id: root

    property real cpuPercent: -1
    property real ramPercent: -1
    property real gpuPercent: -1
    property real lastTotal: 0
    property real lastIdle: 0

    implicitWidth: statText.implicitWidth + Tokens.gapMedium * 2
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
                root.cpuPercent = Math.max(0, Math.min(100, 100 * (1 - dIdle / dTotal)))
            }
            root.lastTotal = total
            root.lastIdle = idle
        }

        var mem = parts[1].trim().split(/\s+/)
        if (mem.length >= 2) {
            var memTotal = parseFloat(mem[0])
            var memAvail = parseFloat(mem[1])
            if (memTotal > 0)
                root.ramPercent = Math.max(0, Math.min(100, 100 * (memTotal - memAvail) / memTotal))
        }

        var gpu = parts[2].trim()
        if (gpu !== "" && !isNaN(parseFloat(gpu)))
            root.gpuPercent = Math.max(0, Math.min(100, parseFloat(gpu)))
        else
            root.gpuPercent = -1
    }

    function refresh() {
        if (!statsProc.running)
            statsProc.running = true
    }

    function fmt(value) {
        return value < 0 ? "--" : String(Math.round(value))
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: statsProc
        command: ["sh", "-c", "s=$(head -n1 /proc/stat); m=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf \"%s %s\", t, a}' /proc/meminfo); g=$(cat /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -n1); printf '%s|%s|%s\\n' \"$s\" \"$m\" \"$g\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(this.text)
        }
    }

    Text {
        id: statText
        anchors.centerIn: parent
        text: "CPU " + root.fmt(root.cpuPercent) + "%  RAM " + root.fmt(root.ramPercent)
            + "%  GPU " + root.fmt(root.gpuPercent) + "%"
        color: Theme.c.colSubtext
        font.family: Tokens.fontNumbers
        font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }
}
