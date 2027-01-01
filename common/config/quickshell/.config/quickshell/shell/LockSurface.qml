import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "shared"

// LockSurface — one monitor's in-shell lock screen (IDLE-2/3/4/10, Phase 11,
// D-180, D-336).
//
// Rendered inside a WlSessionLockSurface (ext-session-lock, Lock.qml). It holds
// what every design shares (battery, time, messages, power actions, the error
// shake) and loads the design chosen in Settings > Lock Screen: LockHorizon or
// LockCookie. The password state lives in the shared LockContext,
// so every monitor shows the same text and pending action.
//
// Settings draws the same designs as small previews (`preview`), which take no
// input and never touch the real LockContext.
FocusScope {
    id: root

    // LockContext, or LockPreviewContext in the Settings previews.
    required property var context
    property bool preview: false
    property string design: ShellSettings.lockDesign
    property string screenName: ""
    property string screenshotPath: ""
    property bool entered: false
    property real shakeX: 0

    focus: !preview
    enabled: !preview

    // --- Battery (bar indicator source: UPower displayDevice) -----------------

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery
        && (battery.isLaptopBattery || battery.type === UPowerDeviceType.Battery)
    readonly property real batteryPercentage: battery && battery.ready
        ? battery.percentage * 100 : -1
    readonly property bool batteryCharging: battery
        && (battery.state === UPowerDeviceState.Charging
            || battery.state === UPowerDeviceState.FullyCharged
            || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool batteryLow: batteryPercentage >= 0
        && batteryPercentage <= ShellSettings.batteryLowThreshold && !batteryCharging

    readonly property bool showBattery: ShellSettings.lockShowBattery
        && hasBattery && batteryPercentage >= 0
    readonly property bool showUser: ShellSettings.lockShowUser
        && context.username !== ""

    // --- Clock / date ---------------------------------------------------------

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    // "9:41 PM" split into digits and day period, which the large clocks draw
    // smaller.
    readonly property var timeParts: Qt.formatDateTime(clock.date,
        ShellSettings.clockFormat).split(" ")
    readonly property string timeDigits: timeParts[0]
    readonly property string timePeriod: timeParts.length > 1 ? timeParts[1] : ""
    readonly property string hours: timeDigits.split(":")[0]
    readonly property string minutes: timeDigits.split(":")[1]
    readonly property string dateText: Qt.formatDateTime(clock.date, "dddd d\u00a0MMMM")

    // --- Actions --------------------------------------------------------------

    function sleep() {
        Quickshell.execDetached(["systemctl", "suspend"])
    }

    // dots requirePasswordToPower: when off, power acts immediately (no PAM
    // prompt); sleep is unchanged.
    function powerAction(action) {
        if (!ShellSettings.lockRequirePasswordToPower) {
            context.unlocked(action)
            return
        }
        context.choosePowerAction(action)
    }

    function confirmIcon() {
        if (context.targetAction === LockContext.Action.Poweroff)
            return "power_settings_new"
        if (context.targetAction === LockContext.Action.Reboot)
            return "restart_alt"
        return "arrow_right_alt"
    }

    function placeholderText() {
        if (context.showFailure) {
            return context.attempts > 1
                ? "Wrong password — try again (" + context.attempts + ")"
                : "Wrong password — try again"
        }
        return context.targetLabel()
    }

    // Clicking anywhere returns keyboard focus to the password field (touch
    // input works; no on-screen keyboard — IDLE-10, D-50).
    MouseArea {
        anchors.fill: parent
        onClicked: root.context.shouldReFocus()
    }

    // --- Design (D-336) -------------------------------------------------------

    Loader {
        anchors.fill: parent
        sourceComponent: root.design === "cookie" ? cookie : horizon
    }

    Component {
        id: horizon
        LockHorizon { surface: root }
    }
    Component {
        id: cookie
        LockCookie { surface: root }
    }

    // Wrong password: horizontal shake (IDLE-4, dots ErrorShake). The designs
    // move their password field by shakeX.
    SequentialAnimation {
        id: shake
        NumberAnimation { target: root; property: "shakeX"; to: -14; duration: Theme.motion(55); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "shakeX"; to: 12; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -8; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 5; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: Theme.motion(70); easing.type: Easing.OutCubic }
    }

    Connections {
        target: root.preview ? null : root.context

        function onFailed() {
            if (!Theme.reduceMotion)
                shake.restart()
        }
    }

    Component.onCompleted: root.entered = true
}
