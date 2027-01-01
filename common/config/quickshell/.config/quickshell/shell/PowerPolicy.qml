import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Applies the choices of Settings → Power that need a running process
// (POWER-7, POWER-8, IDLE-13, IDLE-14, D-342). One instance, in shell.qml; the
// Settings window only saves them.
//
//   - Power mode: set when the power source changes, so a mode picked by hand
//     stays until the charger is plugged in or out. The last source is saved,
//     because the laptop can be unplugged while it is off.
//   - Power saver at low battery: once per discharge; the earlier mode returns
//     when the charger is connected.
//   - Idle timeouts: idle-apply.sh restarts hypridle with those of the current
//     power source.
//   - Power button: a logind inhibitor while the action is not "suspend";
//     power-button.sh then does the work.
Item {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property var battery: UPower.displayDevice
    readonly property bool ready: ShellSettings.loaded && battery && battery.ready && stateLoaded
    readonly property string source: UPower.onBattery ? "battery" : "ac"
    readonly property string sourceProfile: UPower.onBattery
        ? ShellSettings.powerProfileBattery : ShellSettings.powerProfileAc
    readonly property bool low: UPower.onBattery && ShellSettings.powerSaverOnLow
        && battery && battery.ready
        && Math.round(battery.percentage * 100) <= ShellSettings.powerSaverThreshold

    property bool stateLoaded: false
    property string savedSource: ""
    // Mode to return to after the low-battery Power saver, "" when not active.
    property string profileBefore: ""
    property string appliedSourceProfile: ""

    readonly property string idleKey: [source].concat(
        ShellSettings.idleTimeoutKeys.map(key => ShellSettings[key])).join(" ")

    function profileName() {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver: return "power-saver"
        case PowerProfile.Performance: return "performance"
        default: return "balanced"
        }
    }

    function setProfile(name) {
        if (name === "power-saver")
            PowerProfiles.profile = PowerProfile.PowerSaver
        else if (name === "balanced")
            PowerProfiles.profile = PowerProfile.Balanced
        else if (name === "performance" && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance
    }

    function update() {
        if (!ready)
            return
        var sourceChanged = savedSource !== source
        var choiceChanged = appliedSourceProfile !== "" && appliedSourceProfile !== sourceProfile
        savedSource = source
        appliedSourceProfile = sourceProfile

        if (low) {
            if (profileBefore === "") {
                profileBefore = sourceChanged && sourceProfile !== "keep"
                    ? sourceProfile : profileName()
                setProfile("power-saver")
            }
        } else if (profileBefore !== "") {
            // Left alone when another mode was picked by hand meanwhile.
            if (sourceProfile !== "keep" && sourceChanged)
                setProfile(sourceProfile)
            else if (profileName() === "power-saver")
                setProfile(profileBefore)
            profileBefore = ""
        } else if (sourceChanged || choiceChanged) {
            setProfile(sourceProfile)
        }
        stateFile.setText(JSON.stringify({ source: savedSource, profileBefore: profileBefore }) + "\n")
    }

    // UPower reports the source and the charge one after the other.
    Timer {
        id: updateTimer
        interval: 500
        onTriggered: root.update()
    }
    onReadyChanged: {
        updateTimer.restart()
        idleTimer.restart()
    }
    onSourceChanged: updateTimer.restart()
    onSourceProfileChanged: updateTimer.restart()
    onLowChanged: updateTimer.restart()

    Timer {
        id: idleTimer
        interval: 800
        onTriggered: {
            if (idleProc.running)
                restart()
            else
                idleProc.running = true
        }
    }
    onIdleKeyChanged: if (ready) idleTimer.restart()

    Process {
        id: idleProc
        command: ["bash", root.home + "/.config/hypr/scripts/idle-apply.sh"]
    }

    Process {
        running: ShellSettings.loaded && ShellSettings.powerButtonAction !== "suspend"
        command: ["systemd-inhibit", "--what=handle-power-key", "--who=my-arch-linux",
            "--why=Power button action from Settings", "--mode=block", "sleep", "infinity"]
    }

    FileView {
        id: stateFile
        path: ShellState.stateDir + "/power-policy.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root.stateLoaded)
                return
            try {
                const saved = JSON.parse(text())
                root.savedSource = String(saved.source || "")
                root.profileBefore = String(saved.profileBefore || "")
            } catch (e) {
                console.warn("power-policy.json is not valid JSON")
            }
            root.stateLoaded = true
        }
        onLoadFailed: root.stateLoaded = true
    }
}
