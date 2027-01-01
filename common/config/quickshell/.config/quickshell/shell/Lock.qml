import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Lock — the in-shell lock screen (IDLE-2/3/4/10, Phase 11, D-180).
//
// Owns the WlSessionLock (ext-session-lock) of the Quickshell shell process:
// one WlSessionLockSurface per monitor showing a LockSurface, all sharing one
// LockContext (PAM authentication on /etc/pam.d/quickshell-lock, same stack as
// the hyprlock fallback).
//
// Lock paths: Super+L, the session screen Lock tile, the 5-minute hypridle
// listener and lock-before-sleep all go through `loginctl lock-session` →
// hypridle `lock_cmd` = hypr/scripts/lock.sh → `qs -c shell ipc call shell
// lock` → ShellState.requestLock() → beginLock() here. lock.sh falls back to
// hyprlock when the shell is not running.
//
// Lock sequence (dots-hyprland parity):
//   1. if the lock background is the desktop (D-336), capture each monitor with
//      grim into ~/.cache/quickshell-lock (a screenshot is only possible before
//      locking);
//   2. move every monitor's active workspace to a hidden workspace
//      (2147483647 - ws) so the desktop slides out of view while locked;
//   3. lock (ShellState.screenLocked), which maps the lock surfaces.
// Unlock restores the moved workspaces. The locked state and the moved
// workspace ids are persisted in ~/.config/quickshell-state/lock.json keyed by
// HYPRLAND_INSTANCE_SIGNATURE (ShellState), so a shell crash/restart while
// locked re-acquires the lock immediately and the workspaces are still
// restored on unlock.
Scope {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string cacheDir: home + "/.cache/quickshell-lock"

    // Workspace ids are hidden by moving to INT_MAX - ws (dots-hyprland).
    readonly property int hiddenWorkspaceBase: 2147483647
    // Anything above this is already a hidden workspace (never hide twice).
    readonly property int hiddenWorkspaceThreshold: 1000000

    property bool capturing: false
    property var savedWorkspaces: ({})
    property var pendingRestore: ({})

    LockContext { id: lockContext }

    // --- Keyring unlock (dots LockScreen.qml unlockKeyring) -------------------
    // After a successful non-power unlock, feed the accepted password to the
    // keyring helper through UNLOCK_PASSWORD (never as an argument, so it is
    // not visible in the process list).
    Process {
        id: unlockKeyringProc
    }

    function unlockKeyring(password) {
        if (!ShellSettings.lockUnlockKeyring)
            return
        var pw = String(password || "")
        if (pw.length === 0)
            return
        unlockKeyringProc.exec({
            command: ["bash", Quickshell.shellPath("scripts/keyring-unlock.sh")],
            environment: ({ "UNLOCK_PASSWORD": pw })
        })
    }

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    function screenshotPath(screenName) {
        return cacheDir + "/"
            + String(screenName || "screen").replace(/[^A-Za-z0-9._-]/g, "_")
            + ".png"
    }

    // Lock entry point (ShellState.requestLock → lockRequested). With the
    // hyprlock backend selected (dots lock.useHyprlock) start the single
    // hyprlock instance instead of the in-shell WlSessionLock.
    function lock() {
        if (ShellSettings.lockUseHyprlock) {
            Quickshell.execDetached(["bash", "-c", "pidof hyprlock || hyprlock"])
            return
        }
        root.beginLock()
    }

    function beginLock() {
        if (ShellState.screenLocked || capturing)
            return
        // Only a design that shows the desktop needs a picture of it (D-336).
        if (ShellSettings.lockLook.source !== "screenshot") {
            finishLock()
            return
        }
        capturing = true

        // Capture every monitor before the lock surfaces map (1 s cap per
        // output so a broken grim never delays locking for long).
        var lines = ["mkdir -p " + shellQuote(cacheDir)]
        var screens = Quickshell.screens
        for (var i = 0; i < screens.length; i++) {
            var name = String(screens[i].name)
            lines.push("timeout 1 grim -o " + shellQuote(name) + " "
                + shellQuote(screenshotPath(name)) + " >/dev/null 2>&1 || true")
        }
        captureProc.command = ["bash", "-c", lines.join("; ")]
        captureProc.running = true
        captureTimeout.restart()
    }

    // Safety net: lock even if the capture process never exits.
    Timer {
        id: captureTimeout
        interval: 4000
        repeat: false
        onTriggered: root.finishLock()
    }

    Process {
        id: captureProc
        onExited: {
            root.capturing = false
            root.finishLock()
        }
    }

    function finishLock() {
        captureTimeout.stop()
        if (ShellState.screenLocked)
            return
        root.hideWorkspaces()
        ShellState.setLocked(true, root.savedWorkspaces)
    }

    function focusOnWorkspace(monitorName, workspaceId) {
        ShellState.focusMonitor(monitorName)
        ShellState.focusWorkspace(workspaceId)
    }

    // Move each monitor's active workspace to its hidden partner so the
    // desktop slides away behind the lock surface.
    function hideWorkspaces() {
        var next = {}
        var screens = Quickshell.screens
        for (var i = 0; i < screens.length; i++) {
            var name = String(screens[i].name)
            var mon = Hyprland.monitorFor(screens[i])
            var ws = mon ? mon.activeWorkspace : null
            if (!ws)
                continue
            var id = Number(ws.id)
            if (!isFinite(id) || id <= 0 || id >= hiddenWorkspaceThreshold)
                continue
            next[name] = id
            focusOnWorkspace(name, hiddenWorkspaceBase - id)
        }
        root.savedWorkspaces = next
    }

    function restoreWorkspaces(map) {
        if (!map)
            return
        var connected = {}
        for (var i = 0; i < Quickshell.screens.length; i++)
            connected[String(Quickshell.screens[i].name)] = true
        for (var name in map) {
            var id = Number(map[name])
            if (!isFinite(id) || id <= 0)
                continue
            // Unplugged while locked: its workspace would open on another
            // monitor, whose bar has no slot for it (D-330).
            if (!connected[name])
                continue
            focusOnWorkspace(name, id)
        }
    }

    Timer {
        id: restoreTimer
        interval: 150
        repeat: false
        onTriggered: {
            var map = root.pendingRestore
            root.pendingRestore = ({})
            root.restoreWorkspaces(map)
        }
    }

    // Drop the persisted lock state without unlocking (power actions end the
    // session, so the next login must not start locked).
    function clearLockState() {
        captureTimeout.stop()
        ShellState.setLocked(false)
        lockContext.reset()
    }

    function unlock() {
        var map = root.savedWorkspaces
        root.savedWorkspaces = ({})
        clearLockState()
        if (map && Object.keys(map).length > 0) {
            root.pendingRestore = map
            restoreTimer.start()
        }
    }

    Connections {
        target: ShellState
        function onLockRequested() {
            root.lock()
        }
    }

    Connections {
        target: lockContext
        function onUnlocked(action) {
            if (action === LockContext.Action.Poweroff) {
                root.clearLockState()
                Quickshell.execDetached(["systemctl", "poweroff"])
                return
            }
            if (action === LockContext.Action.Reboot) {
                root.clearLockState()
                Quickshell.execDetached(["systemctl", "reboot"])
                return
            }
            root.unlockKeyring(lockContext.lastUnlockedPassword)
            root.unlock()
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: ShellState.screenLocked

        surface: Component {
            WlSessionLockSurface {
                id: lockWindow
                color: "transparent"

                LockSurface {
                    anchors.fill: parent
                    context: lockContext
                    screenName: lockWindow.screen ? String(lockWindow.screen.name) : ""
                    screenshotPath: lockWindow.screen
                        ? root.screenshotPath(String(lockWindow.screen.name)) : ""
                }
            }
        }
    }

    // dots lock.launchOnStartup: lock when the shell starts in a new Hyprland
    // instance (ShellState compares the persisted instance signature). A shell
    // restart within the same instance does not re-lock. Short delay lets the
    // persisted state and settings files load.
    Timer {
        id: launchLockTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (ShellSettings.lockLaunchOnStartup
                && ShellState.isNewHyprlandInstance
                && !ShellState.screenLocked)
                ShellState.requestLock()
        }
    }

    Component.onCompleted: {
        // Shell restart while locked: ShellState restored screenLocked from
        // lock.json; reuse the saved workspaces so unlock restores them.
        if (ShellState.screenLocked)
            root.savedWorkspaces = ShellState.lockWorkspaces
        launchLockTimer.start()
    }
}
