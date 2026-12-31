pragma Singleton

// Pomodoro + stopwatch state — dots-hyprland `TimerService` (D-227, CC-2
// bottom widget). Durations are the dots defaults (25 min focus, 5 min break,
// 15 min long break, 4 cycles). State is persisted in
// ~/.config/quickshell-state/timer.json so a shell restart keeps the timer
// (except the stopwatch, matching dots).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int focusTime: 1500
    readonly property int breakTime: 300
    readonly property int longBreakTime: 900
    readonly property int cyclesBeforeLongBreak: 4

    property bool pomodoroRunning: false
    property bool pomodoroBreak: false
    property int pomodoroCycle: 0
    property int pomodoroStart: 0
    property int pomodoroSecondsLeft: focusTime

    property bool stopwatchRunning: false
    property int stopwatchStart: 0
    property int stopwatchTime: 0
    property var stopwatchLaps: []

    property bool loaded: false
    readonly property string filePath: ShellState.stateDir + "/timer.json"

    readonly property bool pomodoroLongBreak: pomodoroBreak
        && (pomodoroCycle + 1 === cyclesBeforeLongBreak)
    readonly property int pomodoroLapDuration: pomodoroLongBreak
        ? longBreakTime : pomodoroBreak ? breakTime : focusTime

    function secondsNow() {
        return Math.floor(Date.now() / 1000)
    }

    function tenMsNow() {
        return Math.floor(Date.now() / 10)
    }

    function save() {
        timerFile.setText(JSON.stringify({
            pomodoro: {
                running: root.pomodoroRunning,
                start: root.pomodoroStart,
                isBreak: root.pomodoroBreak,
                cycle: root.pomodoroCycle
            },
            stopwatch: {
                running: root.stopwatchRunning,
                start: root.stopwatchStart,
                laps: root.stopwatchLaps
            }
        }))
    }

    // --- Pomodoro ------------------------------------------------------------

    function refreshPomodoro() {
        if (!root.pomodoroRunning)
            return
        if (root.secondsNow() >= root.pomodoroStart + root.pomodoroLapDuration) {
            root.pomodoroBreak = !root.pomodoroBreak
            root.pomodoroStart = root.secondsNow()
            let message = ""
            if (root.pomodoroBreak && root.pomodoroCycle + 1 === root.cyclesBeforeLongBreak)
                message = "Long break: " + Math.floor(root.longBreakTime / 60) + " minutes"
            else if (root.pomodoroBreak)
                message = "Break: " + Math.floor(root.breakTime / 60) + " minutes"
            else
                message = "Focus: " + Math.floor(root.focusTime / 60) + " minutes"
            Quickshell.execDetached(["notify-send", "Pomodoro", message, "-a", "Shell"])
            if (!root.pomodoroBreak)
                root.pomodoroCycle = (root.pomodoroCycle + 1) % root.cyclesBeforeLongBreak
            save()
        }
        root.pomodoroSecondsLeft = root.pomodoroLapDuration
            - (root.secondsNow() - root.pomodoroStart)
    }

    Timer {
        interval: 200
        repeat: true
        running: root.pomodoroRunning
        onTriggered: root.refreshPomodoro()
    }

    function togglePomodoro() {
        root.pomodoroRunning = !root.pomodoroRunning
        if (root.pomodoroRunning)
            root.pomodoroStart = root.secondsNow() + root.pomodoroSecondsLeft
                - root.pomodoroLapDuration
        save()
    }

    function resetPomodoro() {
        root.pomodoroRunning = false
        root.pomodoroBreak = false
        root.pomodoroStart = root.secondsNow()
        root.pomodoroCycle = 0
        root.pomodoroSecondsLeft = root.focusTime
        save()
    }

    // --- Stopwatch -----------------------------------------------------------

    function refreshStopwatch() {
        root.stopwatchTime = root.tenMsNow() - root.stopwatchStart
    }

    Timer {
        interval: 10
        repeat: true
        running: root.stopwatchRunning
        onTriggered: root.refreshStopwatch()
    }

    function toggleStopwatch() {
        if (root.stopwatchRunning) {
            root.stopwatchRunning = false
            save()
        } else {
            if (root.stopwatchTime === 0)
                root.stopwatchLaps = []
            root.stopwatchRunning = true
            root.stopwatchStart = root.tenMsNow() - root.stopwatchTime
            save()
        }
    }

    function stopwatchReset() {
        root.stopwatchTime = 0
        root.stopwatchLaps = []
        root.stopwatchRunning = false
        save()
    }

    function stopwatchRecordLap() {
        const next = (root.stopwatchLaps || []).slice()
        next.push(root.stopwatchTime)
        root.stopwatchLaps = next
        save()
    }

    function loadText(text) {
        let parsed = null
        try {
            parsed = JSON.parse(String(text || ""))
        } catch (e) {
            parsed = null
        }
        root.loaded = true
        if (!parsed || typeof parsed !== "object")
            return
        const p = parsed.pomodoro || {}
        root.pomodoroRunning = !!p.running
        root.pomodoroStart = Number(p.start || 0)
        root.pomodoroBreak = !!p.isBreak
        root.pomodoroCycle = Number(p.cycle || 0)
        root.pomodoroSecondsLeft = root.pomodoroRunning
            ? Math.max(0, root.pomodoroLapDuration
                - (root.secondsNow() - root.pomodoroStart))
            : root.pomodoroLapDuration
        // Dots resets the stopwatch on shell start.
        root.stopwatchRunning = false
        root.stopwatchTime = 0
        root.stopwatchLaps = []
    }

    FileView {
        id: timerFile
        path: root.filePath
        preload: true
        printErrors: false
        onLoaded: root.loadText(timerFile.text())
        onFileChanged: reload()
        watchChanges: true
    }
}
