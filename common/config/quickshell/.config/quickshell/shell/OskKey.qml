import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// On-screen keyboard key — dots-hyprland `OskKey` (D-227). Sends the keycode
// through ydotool; Shift/Ctrl/Alt modkeys latch, double-tapping Shift locks
// caps (dots behaviour).
RippleButton {
    id: root

    property var keyData: ({})
    property string key: String(keyData.label || "")
    property string keyType: String(keyData.keytype || "normal")
    property int keycode: Number(keyData.keycode || 0)
    property string shape: String(keyData.shape || "normal")
    readonly property bool isShift: Ydotool.shiftKeys.indexOf(keycode) >= 0
    readonly property bool isBackspace: key.toLowerCase() === "backspace"
    readonly property bool isEnter: key.toLowerCase() === "enter"
        || key.toLowerCase() === "return"

    readonly property real baseWidth: Tokens.oskKeySize
    readonly property real baseHeight: Tokens.oskKeySize
    readonly property real widthMultiplier: ({
        "normal": 1,
        "fn": 1,
        "tab": 1.6,
        "caps": 1.9,
        "shift": 2.5,
        "control": 1.3
    })[shape] || 1
    readonly property real heightMultiplier: ({
        "normal": 1,
        "fn": 0.7,
        "tab": 1,
        "caps": 1,
        "shift": 1,
        "control": 1
    })[shape] || 1

    toggled: isShift ? Ydotool.shiftMode !== 0 : false
    enabled: shape !== "empty"
    colBackground: shape === "empty"
        ? Tokens.withAlpha(Theme.c.colLayer1, 0) : Theme.c.colLayer1
    colBackgroundHover: Theme.c.colLayer1Hover
    colRipple: Theme.c.colLayer1Active
    buttonRadius: Tokens.radiusSmall
    implicitWidth: baseWidth * widthMultiplier
    implicitHeight: baseHeight * heightMultiplier
    Layout.fillWidth: shape === "space" || shape === "expand"

    Connections {
        target: Ydotool
        enabled: root.isShift
        function onShiftModeChanged() {
            if (Ydotool.shiftMode === 0)
                capsLockTimer.hasStarted = false
        }
    }

    Timer {
        id: capsLockTimer
        property bool hasStarted: false
        property bool canCaps: false
        interval: 300
        function startWaiting() {
            hasStarted = true
            canCaps = true
            start()
        }
        onTriggered: canCaps = false
    }

    downAction: () => {
        Ydotool.press(root.keycode)
        if (root.isShift && Ydotool.shiftMode === 0)
            Ydotool.shiftMode = 1
    }

    releaseAction: () => {
        if (root.keyType === "normal") {
            Ydotool.release(root.keycode)
            if (Ydotool.shiftMode === 1)
                Ydotool.releaseShiftKeys()
        } else if (root.isShift) {
            if (Ydotool.shiftMode === 1) {
                if (!capsLockTimer.hasStarted)
                    capsLockTimer.startWaiting()
                else if (capsLockTimer.canCaps)
                    Ydotool.shiftMode = 2
                else
                    Ydotool.releaseShiftKeys()
            } else if (Ydotool.shiftMode === 2) {
                Ydotool.releaseShiftKeys()
            }
        } else if (root.keyType === "modkey") {
            root.toggled = !root.toggled
            if (!root.toggled) {
                if (root.isShift)
                    Ydotool.releaseShiftKeys()
                else
                    Ydotool.release(root.keycode)
            }
        }
    }

    contentItem: Item {
        MaterialSymbol {
            visible: root.isBackspace || root.isEnter
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            text: root.isBackspace ? "backspace"
                : root.isEnter ? "subdirectory_arrow_left" : ""
            iconSize: Tokens.fontSizeHuge
            color: root.toggled ? Theme.c.colOnPrimary : Theme.c.colOnLayer1
        }
        StyledText {
            visible: !root.isBackspace && !root.isEnter
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(root.shape === "fn"
                ? Tokens.fontSizeSmaller : Tokens.fontSizeLarge)
            color: root.toggled ? Theme.c.colOnPrimary : Theme.c.colOnLayer1
            text: Ydotool.shiftMode === 2
                ? (root.keyData.labelCaps || root.keyData.labelShift
                    || root.keyData.label)
                : Ydotool.shiftMode === 1
                    ? (root.keyData.labelShift || root.keyData.label)
                    : root.keyData.label
        }
    }
}
