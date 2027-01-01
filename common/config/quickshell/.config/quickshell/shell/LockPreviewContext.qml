import QtQuick
import Quickshell

// Stand-in for LockContext in the Settings previews (D-336): a half-typed
// password and nothing that could authenticate, lock or power off.
QtObject {
    readonly property string currentText: "preview".slice(0, 5)
    readonly property bool unlockInProgress: false
    readonly property bool showFailure: false
    readonly property bool capsLockOn: false
    readonly property int attempts: 0
    readonly property int targetAction: LockContext.Action.Unlock
    readonly property string username: String(Quickshell.env("USER") || "")

    function targetLabel() { return "" }
}
