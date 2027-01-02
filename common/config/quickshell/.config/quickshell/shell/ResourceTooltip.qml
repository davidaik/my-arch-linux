import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Tooltip of the resource group in the bar (Stats, BAR-6, D-348, D-358): network,
// CPU and memory are pages of one tooltip, which glides to the hovered item.
// Usage, memory and network values come from the hovered Stats item; the rest
// is read by resource-details.sh, only while the tooltip is open.
BarTooltip {
    id: root

    readonly property var stats: ShellState.resourceTooltipStats
    readonly property string kind: ShellState.resourceTooltipKind
    // Order in the bar; the pages slide in the direction of the pointer.
    readonly property var kinds: ["network", "cpu", "memory"]

    // NaN: this machine does not report the value.
    property real temperature: NaN
    property real fanSpeed: NaN
    property real frequency: NaN
    property real maxFrequency: NaN
    property real swapTotal: 0
    property real swapFree: 0
    // The apps using the most, as { name, icon, value }. Empty until known.
    property var topCpu: []
    property var topMemory: []
    readonly property int topCount: 3

    // Previous sample: CPU usage is the difference between two.
    property var lastTicks: null
    property real lastTotalTicks: 0

    function sideOf(pageKind) {
        return Math.sign(kinds.indexOf(pageKind) - kinds.indexOf(kind))
    }

    function formatMemory(kib) {
        const mib = kib / 1024
        return mib < 1000 ? Math.round(mib) + " MiB"
            : (mib / 1024).toFixed(1) + " GiB"
    }

    function formatPercent(fraction) {
        const percent = fraction * 100
        return (percent < 9.95 ? percent.toFixed(1) : Math.round(percent)) + "%"
    }

    readonly property var interpreters: /^(python|node|bash|sh|dash|zsh|perl|ruby|java|electron|env)[\d.]*$/

    // Processes of one program count as one app. Scripts would all be called
    // like their interpreter, and some programs are named after their version;
    // both go by the process name instead.
    function appKey(name, path) {
        const program = path.replace(/ \(deleted\)$/, "").split("/").pop()
        if (program === "" || /^[\d.]+$/.test(program)
                || interpreters.test(program))
            return name
        return program
    }

    // Desktop entry of a program: the last part of its id (com.google.Chrome) or
    // the program it starts (code). No looser match, which would show a wrong name.
    function entryFor(key) {
        if (interpreters.test(key))
            return null
        const wanted = key.toLowerCase()
        const entries = DesktopEntries.applications.values
            .filter(entry => !entry.noDisplay)
        return entries.find(entry => String(entry.id).replace(/\.desktop$/, "")
                .split(".").pop().toLowerCase() === wanted)
            || entries.find(entry => entry.command.length > 0
                && entry.command[0].split("/").pop().toLowerCase() === wanted)
            || null
    }

    function topApps(usage, format) {
        return Object.keys(usage).filter(key => usage[key] > 0)
            .sort((a, b) => usage[b] - usage[a]).slice(0, topCount)
            .map(key => {
                const entry = entryFor(key)
                return {
                    name: entry && entry.name ? entry.name : key,
                    icon: entry && entry.icon
                        && AppIcons.iconExists(entry.icon) ? entry.icon : "",
                    value: format(usage[key])
                }
            })
    }

    function parse(text) {
        const ticks = {}
        const cpu = {}
        const memory = {}
        let totalTicks = 0
        let newTemperature = NaN
        let newFan = NaN
        let newFrequency = NaN
        let newMaxFrequency = NaN
        for (const line of text.split("\n")) {
            const f = line.split("\t")
            switch (f[0]) {
            case "temp":
                newTemperature = parseFloat(f[1]) / 1000
                break
            case "fan":
                newFan = parseFloat(f[1])
                break
            case "freq":
                newFrequency = parseFloat(f[1]) / 1e6
                newMaxFrequency = parseFloat(f[2]) / 1e6
                break
            case "swap":
                swapTotal = parseFloat(f[1])
                swapFree = parseFloat(f[2])
                break
            case "cpu":
                totalTicks = parseFloat(f[1])
                break
            case "proc": {
                const pid = f[1]
                const key = appKey(f[4], f[5] || "")
                ticks[pid] = parseFloat(f[2])
                memory[key] = (memory[key] || 0) + parseFloat(f[3])
                if (lastTicks) {
                    // A process started since then counts from zero.
                    const used = ticks[pid] - (lastTicks[pid] || 0)
                    cpu[key] = (cpu[key] || 0) + Math.max(0, used)
                }
                break
            }
            }
        }
        if (totalTicks <= 0)
            return
        temperature = newTemperature
        fanSpeed = newFan
        frequency = newFrequency
        maxFrequency = newMaxFrequency
        topMemory = topApps(memory, kib => formatMemory(kib))
        const elapsed = totalTicks - lastTotalTicks
        if (lastTicks && elapsed > 0)
            topCpu = topApps(cpu, used => formatPercent(used / elapsed))
        lastTicks = ticks
        lastTotalTicks = totalTicks
    }

    open: ShellState.resourceTooltipOpen && stats !== null
    tooltipScreen: ShellState.resourceTooltipScreen
    anchorX: ShellState.resourceTooltipAnchorX
    anchorY: ShellState.resourceTooltipAnchorY
    currentPage: kind === "cpu" ? cpuPage
        : kind === "memory" ? memoryPage : networkPage
    minimumWidth: Tokens.barTooltipResourceWidth

    // An old sample would give the average since the tooltip was last open.
    onOpenChanged: {
        if (!open)
            return
        lastTicks = null
        topCpu = []
    }

    Timer {
        // The second sample comes soon, so that the CPU list fills quickly.
        interval: root.lastTicks && root.topCpu.length === 0 ? 500
            : Math.max(1000, ShellSettings.resourcesUpdateInterval || 3000)
        repeat: true
        running: root.open
        triggeredOnStart: true
        onTriggered: if (!details.running) details.running = true
    }

    Process {
        id: details
        command: ["bash", Quickshell.shellPath("scripts/resource-details.sh")]
        stdout: StdioCollector {
            onStreamFinished: if (root.open) root.parse(this.text)
        }
    }

    // Always the same number of rows, so the card keeps its size while loading.
    component TopApps: ColumnLayout {
        id: list

        property var apps: []

        Layout.fillWidth: true
        spacing: Tokens.settingsGroupGap

        Repeater {
            model: root.topCount

            BarTooltipRow {
                required property int index
                readonly property var app: list.apps[index] || null

                first: index === 0
                last: index === root.topCount - 1
                rowIcon: "apps"
                rowImage: app ? app.icon : ""
                rowLabel: app ? app.name : "…"
                rowValue: app ? app.value : ""
            }
        }
    }

    BarTooltipPage {
        id: networkPage
        side: root.sideOf("network")
        animated: root.gliding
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

    BarTooltipPage {
        id: cpuPage

        readonly property bool hasTemperature: !isNaN(root.temperature)
        readonly property bool hasFrequency: !isNaN(root.frequency)
        readonly property bool hasFan: !isNaN(root.fanSpeed)

        side: root.sideOf("cpu")
        animated: root.gliding
        icon: "planner_review"
        title: "CPU"
        subtitle: root.stats ? Math.round(root.stats.cpuUsage * 100) + "% in use" : ""

        ColumnLayout {
            Layout.fillWidth: true
            visible: cpuPage.hasTemperature || cpuPage.hasFrequency || cpuPage.hasFan
            spacing: Tokens.settingsGroupGap

            BarTooltipRow {
                visible: cpuPage.hasTemperature
                first: true
                last: !cpuPage.hasFrequency && !cpuPage.hasFan
                rowIcon: "device_thermostat"
                rowLabel: "Temperature"
                rowValue: Math.round(root.temperature) + " °C"
            }
            BarTooltipRow {
                visible: cpuPage.hasFrequency
                first: !cpuPage.hasTemperature
                last: !cpuPage.hasFan
                rowIcon: "speed"
                rowLabel: "Clock speed"
                rowValue: root.frequency.toFixed(1) + (root.maxFrequency > 0
                    ? " of " + root.maxFrequency.toFixed(1) : "") + " GHz"
            }
            BarTooltipRow {
                visible: cpuPage.hasFan
                first: !cpuPage.hasTemperature && !cpuPage.hasFrequency
                last: true
                rowIcon: "mode_fan"
                rowLabel: "Fan"
                rowValue: root.fanSpeed > 0 ? Math.round(root.fanSpeed) + " rpm" : "Off"
            }
        }
        TopApps {
            apps: root.topCpu
        }
    }

    BarTooltipPage {
        id: memoryPage

        readonly property real total: root.stats ? root.stats.memoryTotal : 0
        readonly property real available: root.stats ? root.stats.memoryAvailable : 0
        readonly property real swapUsed: root.swapTotal - root.swapFree
        // Below 1 MiB it is as good as unused.
        readonly property bool showSwap: swapUsed >= 1024

        side: root.sideOf("memory")
        animated: root.gliding
        icon: "memory"
        title: "Memory"
        subtitle: root.formatMemory(total - available) + " of "
            + root.formatMemory(total) + " in use"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.settingsGroupGap

            BarTooltipRow {
                first: true
                last: !memoryPage.showSwap
                rowIcon: "check_circle"
                rowLabel: "Available"
                rowValue: root.formatMemory(memoryPage.available)
            }
            BarTooltipRow {
                visible: memoryPage.showSwap
                last: true
                rowIcon: "swap_horiz"
                rowLabel: "Swap"
                rowValue: root.formatMemory(memoryPage.swapUsed) + " of "
                    + root.formatMemory(root.swapTotal)
            }
        }
        TopApps {
            apps: root.topMemory
        }
    }
}
