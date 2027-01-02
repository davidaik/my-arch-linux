pragma Singleton

// LauncherHistory — when and how often apps were started from the launcher or
// the dock (LAUNCH-7, LAUNCH-9, D-351, D-352). It feeds both the recent apps
// and the usage ranking, in ~/.config/quickshell-state/launcher-history.json:
//   { "<desktop entry id>": { "last": <ms>, "score": <number> } }
// Every start adds 1 to the score, which halves every `halfLifeDays`.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int halfLifeDays: 7
    readonly property int maxApps: 100
    readonly property bool enabled: ShellSettings.launcherShowRecent
        || ShellSettings.launcherRankByUsage

    property var apps: ({})
    readonly property bool empty: Object.keys(apps).length === 0
    // Newest first
    readonly property var recentIds: Object.keys(apps).sort(
        (a, b) => apps[b].last - apps[a].last)

    function usage(id) {
        var item = apps[id]
        if (!item)
            return 0
        var days = Math.max(0, Date.now() - item.last) / 86400000
        return item.score * Math.pow(0.5, days / halfLifeDays)
    }

    function record(id) {
        var key = String(id || "")
        if (!enabled || key === "")
            return
        var next = Object.assign({}, apps)
        next[key] = { last: Date.now(), score: usage(key) + 1 }
        var ids = Object.keys(next).sort((a, b) => next[b].last - next[a].last)
        for (var i = maxApps; i < ids.length; i++)
            delete next[ids[i]]
        store(next)
    }

    function remove(id) {
        var next = Object.assign({}, apps)
        delete next[id]
        store(next)
    }

    function clear() {
        store({})
    }

    function store(next) {
        apps = next
        file.setText(JSON.stringify(next, null, 2) + "\n")
    }

    function load(text) {
        var data = null
        try {
            data = JSON.parse(String(text || "{}"))
        } catch (e) {
            console.warn("launcher-history.json is not valid JSON; starting empty")
        }
        var next = {}
        for (var id in data || {}) {
            var last = Number(data[id]?.last)
            var score = Number(data[id]?.score)
            if (last > 0 && score > 0)
                next[id] = { last: last, score: score }
        }
        apps = next
    }

    // Settings runs as its own process, so the file is watched for its Clear.
    FileView {
        id: file
        path: ShellSettings.stateDir + "/launcher-history.json"
        blockLoading: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onLoaded: root.load(text())
        onFileChanged: reload()
    }
}
