import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// LockSurface — one monitor's in-shell lock screen (IDLE-2/3/4/10, Phase 11,
// D-180 — dots-hyprland LockSurface parity).
//
// Rendered inside a WlSessionLockSurface (ext-session-lock, Lock.qml). The
// background is the screenshot of the desktop taken right before locking
// (grim, cached in ~/.cache/quickshell-lock), blurred and zoomed with the
// expressive slow spatial motion; on top sit the large clock + date, the user
// and keyboard-layout indicators, the password toolbar with material-shape
// dots, the battery indicator and the sleep / power / reboot buttons (power
// and reboot require the password: the confirm button turns into the chosen
// action). All state lives in the shared LockContext so every monitor shows
// the same password and pending action.
FocusScope {
    id: root

    required property LockContext context
    property string screenName: ""
    property string screenshotPath: ""
    property bool entered: false

    focus: true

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

    // --- Clock / date ---------------------------------------------------------

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property string timeText: Qt.formatDateTime(clock.date,
        ShellSettings.clockFormat)
    // dots DateTime.longDate default format (dddd, dd/MM)
    readonly property string dateText: Qt.formatDateTime(clock.date, "dddd, dd/MM")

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

    // --- Background: blurred, zoomed screenshot of the desktop (DESIGN-4/7) ---
    //
    // dots-hyprland parity (Background.qml): the wallpaper is blurred heavily
    // (lock.blur.radius 100, extraZoom 1.1) and then darkened by a layer-0
    // scrim at 70 % alpha (dots: transparentize(colLayer0, 0.7)). All lock
    // labels sit on that scrim in colOnLayer0, the toolbar colour dots use
    // for the clock/date in locked mode.

    Item {
        id: background
        anchors.fill: parent
        clip: true
        // dots Background.qml: lock blur scales the wallpaper by extraZoom
        // only when blur is enabled (scale 1 when blur is off).
        scale: root.entered ? (ShellSettings.lockBlurEnable
            ? ShellSettings.lockBlurExtraZoom : 1.0) : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationSlowSpatial)
                easing.type: Easing.OutCubic
            }
        }

        // Fallback while no screenshot exists (theme surface gradient, same
        // treatment as the greeter background).
        Rectangle {
            anchors.fill: parent
            color: Theme.c.colBackground
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.c.colSurfaceContainerLowest }
                GradientStop { position: 0.55; color: Theme.c.colSurface }
                GradientStop { position: 1.0; color: Theme.c.colSurfaceContainerHigh }
            }
        }

        Image {
            id: screenshot
            anchors.fill: parent
            source: root.screenshotPath !== "" ? "file://" + root.screenshotPath : ""
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        // Blur only — no brightness/saturation tweaks: dots blurs the wallpaper
        // (GaussianBlur radius 100) and darkens with the scrim below.
        MultiEffect {
            anchors.fill: parent
            source: screenshot
            visible: screenshot.status === Image.Ready
            // dots Background.qml: lock.blur.enable toggles the blur loader.
            blurEnabled: ShellSettings.lockBlurEnable
            blur: 1.0
            blurMax: 64
            autoPaddingEnabled: false
        }

        // dots-hyprland lock scrim (Background.qml), inside the blur loader and
        // only when blur is enabled: ColorUtils.transparentize(colLayer0, 0.7).
        // With blur off the plain screenshot is shown; the solid toolbar
        // islands and raised clock labels keep the screen readable (the
        // fallback gradient above also remains behind it).
        Rectangle {
            anchors.fill: parent
            visible: ShellSettings.lockBlurEnable
            color: Tokens.withAlpha(Theme.c.colLayer0Base, 0.7)
        }
    }

    // Clicking anywhere returns keyboard focus to the password field (touch
    // input works; no on-screen keyboard — IDLE-10, D-50).
    MouseArea {
        anchors.fill: parent
        onClicked: {
            field.forceActiveFocus()
            root.context.shouldReFocus()
        }
    }

    // --- Clock, date and the Locked badge -----------------------------------
    //
    // Shared background clock in its locked style (D-201): dots ClockWidget
    // with the locked clock style (cookie or digital), the configured quote
    // and the "Locked" badge, centred on the blurred background. The lock
    // screen keeps its own blurred screenshot surface behind it.

    ClockContent {
        anchors.centerIn: parent
        locked: true
        forceCenter: ShellSettings.lockCenterClock
        showLockedText: ShellSettings.lockShowLockedText
        colText: Theme.c.colOnLayer0
        positionX: 0
        screenWidth: root.width
    }

    // --- Bottom controls: user + layout | password toolbar | battery + power --

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        // dots LockSurface main toolbar bottomMargin: 20
        anchors.bottomMargin: 20
        spacing: 10

        // dots LockSurface: the bottom toolbar row scales in from 0.9 and fades
        // (toolbarScale / toolbarOpacity).
        opacity: root.entered ? 1 : 0
        scale: root.entered ? 1 : 0.9

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.OutCubic
            }
        }

        // Caps Lock hint (IDLE-4): polled from hyprctl while locked.
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: root.context.capsLockOn
            spacing: 6

            Icon {
                name: "keyboard_capslock"
                size: 16
                color: Theme.c.colError
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                text: "Caps Lock is on"
                color: Theme.c.colError
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
                Layout.alignment: Qt.AlignVCenter
            }
        }

        RowLayout {
            id: bottomRow
            Layout.alignment: Qt.AlignHCenter
            spacing: 10

            // Left island: user + keyboard layout (dots left toolbar).
            Island {
                Layout.alignment: Qt.AlignVCenter
                marginLeft: 18
                marginRight: 16

                Icon {
                    visible: root.context.username !== ""
                    name: "account_circle"
                    size: Tokens.fontSizeHuge
                    fill: 1
                    color: Theme.c.colOnSurfaceVariant
                    Layout.alignment: Qt.AlignVCenter
                }

                Text {
                    visible: root.context.username !== ""
                    text: root.context.username
                    color: Theme.c.colOnSurfaceVariant
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                    Layout.alignment: Qt.AlignVCenter
                }

                Icon {
                    name: "keyboard_alt"
                    size: Tokens.fontSizeHuge
                    fill: 1
                    color: Theme.c.colOnSurfaceVariant
                    Layout.alignment: Qt.AlignVCenter
                }

                XkbIndicator {
                    alwaysVisible: true
                    color: Theme.c.colOnSurfaceVariant
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            // Password toolbar — dots Toolbar + ToolbarTextField + ToolbarButton:
            // an opaque surfaceContainer pill holding a colLayer1 rounded field
            // (15 px colOnLayer1 text, colSubtext placeholder) and a primary
            // circular confirm button with a colOnPrimary icon.
            Island {
                id: mainToolbar
                // dots: ToolbarTextField 200 + 40 confirm + 4 spacing + 16 padding
                Layout.preferredWidth: 260
                Layout.alignment: Qt.AlignVCenter

                transform: Translate { id: toolbarShift; x: 0 }

                // Wrong password: horizontal shake (IDLE-4, dots ErrorShake).
                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: toolbarShift; property: "x"; to: -14; duration: Theme.motion(55); easing.type: Easing.OutCubic }
                    NumberAnimation { target: toolbarShift; property: "x"; to: 12; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
                    NumberAnimation { target: toolbarShift; property: "x"; to: -8; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
                    NumberAnimation { target: toolbarShift; property: "x"; to: 5; duration: Theme.motion(55); easing.type: Easing.InOutQuad }
                    NumberAnimation { target: toolbarShift; property: "x"; to: 0; duration: Theme.motion(70); easing.type: Easing.OutCubic }
                }

                Rectangle {
                    id: fieldBox
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: height / 2
                    color: Theme.c.colLayer1
                    border.width: root.context.showFailure ? 2 : 0
                    border.color: Theme.c.colError

                    Behavior on border.color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 4

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                visible: field.text.length === 0
                                text: root.placeholderText()
                                elide: Text.ElideRight
                                color: root.context.showFailure
                                    ? Theme.c.colError : Theme.c.colSubtext
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                font.weight: Tokens.weightBody
                                textFormat: Text.PlainText
                            }

                            TextInput {
                                id: field
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                // The real characters are drawn by PasswordDots
                                // as material shapes; the TextInput itself stays
                                // invisible (masked, IDLE-4). Its native blinking
                                // caret is suppressed too — it sat at the text
                                // start while PasswordDots drew its own caret
                                // after the last shape (misaligned, D-180).
                                echoMode: TextInput.Password
                                passwordCharacter: "●"
                                // Material-shape dots draw the characters when
                                // enabled; otherwise show the native password
                                // glyphs (colOnLayer1) and caret (dots
                                // LockSurface materialShapeChars).
                                color: ShellSettings.lockMaterialShapeChars
                                    ? "transparent" : Theme.c.colOnLayer1
                                cursorVisible: !ShellSettings.lockMaterialShapeChars
                                selectionColor: Theme.c.colSecondaryContainer
                                selectedTextColor: ShellSettings.lockMaterialShapeChars
                                    ? "transparent" : Theme.c.colOnSecondaryContainer
                                enabled: !root.context.unlockInProgress
                                inputMethodHints: Qt.ImhSensitiveData
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                onTextChanged: if (text !== root.context.currentText)
                                    root.context.currentText = text
                                onAccepted: root.context.tryUnlock()
                                Keys.onEscapePressed: event => {
                                    root.context.clearText()
                                    event.accepted = true
                                }
                            }

                            PasswordDots {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: implicitHeight
                                visible: root.context.currentText.length > 0
                                    && ShellSettings.lockMaterialShapeChars
                                length: root.context.currentText.length
                            }
                        }
                    }
                }

                // Caps Lock indicator inside the toolbar (IDLE-4 hint).
                Icon {
                    visible: root.context.capsLockOn
                    name: "keyboard_capslock"
                    size: Tokens.fontSizeHuge
                    color: Theme.c.colError
                    Layout.alignment: Qt.AlignVCenter
                }

                // Confirm: unlocks, or runs the chosen power action once the
                // password is accepted (dots ToolbarButton, colPrimary +
                // colOnPrimary icon).
                Rectangle {
                    id: confirmButton
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    Layout.alignment: Qt.AlignVCenter
                    radius: width / 2
                    color: Theme.c.colPrimary
                    opacity: root.context.unlockInProgress ? 0.55 : 1.0

                    Icon {
                        anchors.centerIn: parent
                        name: root.confirmIcon()
                        size: 24
                        color: Theme.c.colOnPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.context.unlockInProgress
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.context.tryUnlock()
                    }
                }
            }

            // Right island: battery + sleep / power / reboot (dots right toolbar).
            Island {
                Layout.alignment: Qt.AlignVCenter
                marginLeft: 18

                RowLayout {
                    visible: root.hasBattery && root.batteryPercentage >= 0
                    spacing: 4
                    Layout.alignment: Qt.AlignVCenter

                    Icon {
                        name: root.batteryCharging ? "bolt" : "battery_android_full"
                        size: Tokens.fontSizeHuge
                        fill: 1
                        color: root.batteryLow ? Theme.c.colError : Theme.c.colOnSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        // dots shows the number only (IconAndTextPair text)
                        text: String(Math.round(root.batteryPercentage))
                        color: root.batteryLow ? Theme.c.colError : Theme.c.colOnSurfaceVariant
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                LockIconButton {
                    icon: "dark_mode"
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: Quickshell.execDetached(["systemctl", "suspend"])
                }

                LockIconButton {
                    icon: "power_settings_new"
                    toggled: root.context.targetAction === LockContext.Action.Poweroff
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: {
                        // dots requirePasswordToPower: when off, power acts
                        // immediately (no PAM prompt); sleep is unchanged.
                        if (!ShellSettings.lockRequirePasswordToPower) {
                            root.context.unlocked(LockContext.Action.Poweroff)
                            return
                        }
                        root.context.choosePowerAction(LockContext.Action.Poweroff)
                    }
                }

                LockIconButton {
                    icon: "restart_alt"
                    toggled: root.context.targetAction === LockContext.Action.Reboot
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: {
                        if (!ShellSettings.lockRequirePasswordToPower) {
                            root.context.unlocked(LockContext.Action.Reboot)
                            return
                        }
                        root.context.choosePowerAction(LockContext.Action.Reboot)
                    }
                }
            }
        }
    }

    // --- Shared-state wiring --------------------------------------------------

    Connections {
        target: root.context

        function onCurrentTextChanged() {
            if (field.text !== root.context.currentText)
                field.text = root.context.currentText
        }

        function onShouldReFocus() {
            field.forceActiveFocus()
        }

        function onFailed() {
            if (!Theme.reduceMotion)
                shake.restart()
        }
    }

    Component.onCompleted: {
        field.text = root.context.currentText
        root.entered = true
        field.forceActiveFocus()
    }

    // --- Components -----------------------------------------------------------

    // dots-hyprland Toolbar: opaque m3 surfaceContainer pill (56 px, radius
    // height/2, 8 px padding) with the elevation shadow — the lock toolbars use
    // the solid surface so every label keeps full Material contrast over the
    // blurred wallpaper (dots Toolbar.qml: color m3surfaceContainer, shadow
    // blur 0.9 * elevationMargin, offset (0, 1), spread 1, colShadow).
    component Island: Item {
        id: island

        property real marginLeft: 8
        property real marginRight: 8
        property real marginY: 8

        default property alias content: islandRow.data

        implicitWidth: islandRow.implicitWidth + marginLeft + marginRight
        implicitHeight: 56

        RectangularShadow {
            anchors.fill: islandSurface
            radius: islandSurface.radius
            blur: 9
            offset: Qt.vector2d(0.0, 1.0)
            spread: 1
            color: Theme.c.colShadow
            cached: true
        }

        Rectangle {
            id: islandSurface
            anchors.fill: parent
            radius: height / 2
            color: Theme.c.colSurfaceContainer
        }

        RowLayout {
            id: islandRow
            anchors.fill: parent
            anchors.leftMargin: island.marginLeft
            anchors.rightMargin: island.marginRight
            anchors.topMargin: island.marginY
            anchors.bottomMargin: island.marginY
            spacing: 4
        }
    }

    // dots-hyprland IconToolbarButton: 40 px circle, hover colLayer1Hover,
    // toggled colSecondaryContainer with a colOnSecondaryContainer 22 px icon
    // (otherwise colOnSurfaceVariant).
    component LockIconButton: Rectangle {
        id: button

        property string icon: ""
        property bool toggled: false

        signal clicked()

        implicitWidth: 40
        implicitHeight: 40
        radius: width / 2
        color: toggled ? Theme.c.colSecondaryContainer
            : (pointer.containsMouse ? Theme.c.colLayer1Hover : "transparent")

        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        Icon {
            anchors.centerIn: parent
            name: button.icon
            size: 22
            color: button.toggled
                ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurfaceVariant
        }

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }
}
