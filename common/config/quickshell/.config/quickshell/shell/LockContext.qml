import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// LockContext — shared state of the in-shell lock screen (IDLE-2/3/4/10,
// Phase 11, D-180).
//
// One instance lives in Lock.qml and is shared by every monitor's
// WlSessionLockSurface, so the typed password, the failure state and the
// pending power action are the same on all screens (dots-hyprland parity,
// LockContext). Authentication uses a PamContext on the dedicated
// `/etc/pam.d/quickshell-lock` service written by common/scripts/idle.sh —
// the same `auth include login` stack as the hyprlock fallback, so
// pam_faillock counts failed attempts for both lock screens and sudo/login.
Scope {
    id: root

    enum Action {
        Unlock,
        Poweroff,
        Reboot
    }

    // Emitted on a successful PAM authentication with the pending action
    // (Lock.qml unlocks or powers off / reboots).
    signal unlocked(var action)
    // Emitted on a failed attempt so every surface can shake the toolbar.
    signal failed()
    // Asks each surface to put keyboard focus back into the password field
    // (after a failed attempt, a power-button choice, a wake, a click).
    signal shouldReFocus()

    property string currentText: ""
    // Password of the last successful authentication, read by Lock.qml to
    // unlock the login keyring (dots LockScreen.qml unlockKeyring). Cleared on
    // reset; never logged.
    property string lastUnlockedPassword: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property int attempts: 0
    property int targetAction: LockContext.Action.Unlock
    readonly property string username: String(Quickshell.env("USER") || "")

    // Caps Lock state for the keyboard hint (polled from `hyprctl devices` only
    // while locked). Quickshell's TextInput does not expose the modifier state.
    property bool capsLockOn: false

    function reset() {
        currentText = ""
        lastUnlockedPassword = ""
        unlockInProgress = false
        showFailure = false
        attempts = 0
        targetAction = LockContext.Action.Unlock
        clearTimer.stop()
        if (pam.active)
            pam.abort()
    }

    function clearText() {
        currentText = ""
    }

    function resetTargetAction() {
        targetAction = LockContext.Action.Unlock
    }

    // Power / reboot buttons: selecting the action again cancels it, choosing
    // another one switches to it; the action only runs after the password is
    // accepted (dots-hyprland requirePasswordToPower).
    function choosePowerAction(action) {
        if (targetAction === action)
            targetAction = LockContext.Action.Unlock
        else
            targetAction = action
        showFailure = false
        shouldReFocus()
    }

    function targetLabel() {
        if (targetAction === LockContext.Action.Poweroff)
            return "Password to shut down"
        if (targetAction === LockContext.Action.Reboot)
            return "Password to reboot"
        return "Enter password"
    }

    function tryUnlock() {
        if (unlockInProgress)
            return
        if (currentText.length === 0) {
            shouldReFocus()
            return
        }
        unlockInProgress = true
        showFailure = false
        if (!pam.start())
            failAttempt()
    }

    function failAttempt() {
        unlockInProgress = false
        attempts = attempts + 1
        currentText = ""
        showFailure = true
        clearTimer.stop()
        failed()
        shouldReFocus()
    }

    // Clear an abandoned password entry after 10 s (dots-hyprland behaviour);
    // never while PAM is checking it.
    Timer {
        id: clearTimer
        interval: 10000
        repeat: false
        onTriggered: if (!root.unlockInProgress)
            root.clearText()
    }

    onCurrentTextChanged: {
        if (currentText.length > 0) {
            if (showFailure)
                showFailure = false
            clearTimer.restart()
        } else {
            clearTimer.stop()
        }
    }

    PamContext {
        id: pam

        // The PAM service written by common/scripts/idle.sh (IDLE-4, D-180):
        // `auth include login` — login password + pam_faillock.
        config: "quickshell-lock"
        user: root.username

        onPamMessage: {
            if (pam.responseRequired)
                pam.respond(root.currentText)
        }

        onCompleted: result => {
            if (result === PamResult.Success) {
                var action = root.targetAction
                var password = root.currentText
                root.unlockInProgress = false
                root.currentText = ""
                root.lastUnlockedPassword = password
                root.showFailure = false
                root.attempts = 0
                root.targetAction = LockContext.Action.Unlock
                clearTimer.stop()
                root.unlocked(action)
            } else {
                root.failAttempt()
            }
        }

        onError: error => {
            root.failAttempt()
        }
    }

    // --- Caps Lock polling (only while the lock screen is up) -----------------

    Timer {
        interval: 500
        repeat: true
        running: ShellState.screenLocked
        onTriggered: if (!capsProc.running)
            capsProc.running = true
        onRunningChanged: if (running && !capsProc.running)
            capsProc.running = true
    }

    Process {
        id: capsProc
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var caps = false
                try {
                    var parsed = JSON.parse(String(this.text || "{}"))
                    var boards = parsed.keyboards || []
                    for (var i = 0; i < boards.length; i++) {
                        if (boards[i].capsLock === true) {
                            caps = true
                            break
                        }
                    }
                } catch (e) {
                    caps = false
                }
                root.capsLockOn = caps
            }
        }
    }

    onCapsLockOnChanged: if (!ShellState.screenLocked && capsLockOn)
        capsLockOn = false
}
