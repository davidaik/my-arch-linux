import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Session screen (SESS-1, Phase 11, D-181, D-182) — dots-hyprland
// `sessionScreen` parity. Full-screen overlay on the active monitor opened by
// Ctrl+Alt+Delete (`hl.dsp.global("quickshell:sessionToggle")`), the control
// center's power button, the `sessionToggle`/`sessionOpen`/`sessionClose`
// global shortcuts and the shell IPC (`shell toggle session`): a 4-column grid
// of 120 px action tiles — Lock, Sleep, Logout, Task Manager, Hibernate (only
// when a hibernation target exists — D-32: zram only, so hidden on the Dell),
// Shutdown, Reboot, Reboot to firmware. Arrow keys move the focus, Enter runs
// the focused tile, the focused/hovered action's name is the subtitle pill
// under the grid, Esc or clicking anywhere cancels. Before acting it warns
// when a package manager or a download is running (dots SessionWarnings).
// Destructive actions (Logout, Shutdown, Reboot, Reboot to firmware) ask for
// confirmation first (D-41, D-182) in the shared dialog (D-335), instead of
// dots' immediate action. The warnings are repeated there.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "session"

    // dots SessionScreen actions in grid order (row 1: Lock, Sleep, Logout,
    // Task Manager; row 2: Hibernate, Shutdown, Reboot, Reboot to firmware).
    readonly property var actions: [
        { id: "lock", icon: "lock", label: "Lock", available: true },
        { id: "sleep", icon: "dark_mode", label: "Sleep", available: true },
        { id: "logout", icon: "logout", label: "Logout", available: true },
        { id: "taskManager", icon: "browse_activity", label: "Task Manager", available: true },
        { id: "hibernate", icon: "downloading", label: "Hibernate", available: hibernateAvailable },
        { id: "shutdown", icon: "power_settings_new", label: "Shutdown", available: true },
        { id: "reboot", icon: "restart_alt", label: "Reboot", available: true },
        { id: "firmware", icon: "settings_applications", label: "Reboot to firmware settings", available: true }
    ]
    readonly property var visibleActions: actions.filter(function (a) {
        return a.available
    })

    readonly property string focusedLabel: {
        var list = visibleActions
        if (focusIndex < 0 || focusIndex >= list.length)
            return ""
        return list[focusIndex].label
    }
    // Subtitle pill under the grid: the hovered tile wins over the focused one
    // (dots shows the focused button's text; hover shows its label).
    readonly property string subtitle: hoveredLabel !== "" ? hoveredLabel : focusedLabel

    property bool hibernateAvailable: false
    property bool packageManagerRunning: false
    property bool downloadRunning: false
    property int focusIndex: 0
    property string hoveredLabel: ""
    // Confirmation (D-41, D-182): id of the action waiting for confirmation,
    // or "". `shownAction` keeps the dialog's text while it closes.
    property string pendingAction: ""
    property string shownAction: ""
    readonly property bool hasWarning: packageManagerRunning || downloadRunning

    function refresh() {
        packageManagerRunning = false
        downloadRunning = false
        hibernateAvailable = false
        if (!pkgProc.running)
            pkgProc.running = true
        if (!downloadProc.running)
            downloadProc.running = true
        if (!hibernationProc.running)
            hibernationProc.running = true
    }

    function focusTile(index) {
        var n = visibleActions.length
        if (index < 0 || index >= n)
            return
        var cols = Tokens.sessionGridColumns
        // Left/right never wrap onto another row; up/down step one row.
        if (Math.abs(index - focusIndex) === 1
                && Math.floor(index / cols) !== Math.floor(focusIndex / cols))
            return
        focusIndex = index
    }

    // Focus the delegate at `index` once the focus index (or the open state)
    // has propagated to the Repeater delegates.
    function ensureFocus(index) {
        Qt.callLater(function () {
            if (!root.isOpen || root.focusIndex !== index)
                return
            var item = tileRepeater.itemAt(index)
            if (item)
                item.forceActiveFocus()
        })
    }

    // Destructive actions ask before acting (D-41, D-182); Lock, Sleep, Task
    // Manager and Hibernate run immediately.
    function needsConfirmation(id) {
        return id === "logout" || id === "shutdown" || id === "reboot"
            || id === "firmware"
    }

    function actionLabel(id) {
        if (id === "logout") return "Log out"
        if (id === "shutdown") return "Shut down"
        if (id === "reboot") return "Reboot"
        if (id === "firmware") return "Reboot to firmware"
        return ""
    }

    function actionIcon(id) {
        var action = actions.find(function (a) { return a.id === id })
        return action ? action.icon : ""
    }

    function confirmText(id) {
        var loss = "Open apps will close. Unsaved work will be lost."
        return id === "firmware"
            ? "The computer restarts into its firmware settings. " + loss : loss
    }

    function requestAction(id) {
        if (needsConfirmation(id)) {
            shownAction = id
            pendingAction = id
            return
        }
        performAction(id)
    }

    function cancelConfirmation() {
        if (pendingAction === "")
            return
        pendingAction = ""
        ensureFocus(focusIndex)
    }

    function performAction(id) {
        // Close first: every action replaces or hides the session (dots hides
        // the session screen on click).
        pendingAction = ""
        ShellState.closeOverlay()
        // Detached like the control-center session card (D-165): the command
        // must outlive the overlay state change. Lock goes through logind so
        // hypridle's lock_cmd shows the same lock screen (IDLE-3, D-180).
        if (id === "lock") {
            Quickshell.execDetached(["loginctl", "lock-session"])
            return
        }
        if (id === "sleep") {
            Quickshell.execDetached(["systemctl", "suspend"])
            return
        }
        if (id === "logout") {
            if (Hyprland.usingLua)
                Hyprland.dispatch("hl.dsp.exit()")
            else
                Hyprland.dispatch("exit")
            return
        }
        if (id === "taskManager") {
            // dots opens plasma-systemmonitor; the minimal app set uses the
            // btop TUI in foot (D-181, common/dependencies/shell.txt).
            Quickshell.execDetached(["foot", "-e", "btop"])
            return
        }
        if (id === "hibernate") {
            Quickshell.execDetached(["bash", "-c", "systemctl hibernate || loginctl hibernate"])
            return
        }
        if (id === "shutdown") {
            Quickshell.execDetached(["systemctl", "poweroff"])
            return
        }
        if (id === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"])
            return
        }
        if (id === "firmware") {
            Quickshell.execDetached(["systemctl", "reboot", "--firmware-setup"])
        }
    }

    screen: ShellState.activeScreen
    visible: isOpen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-session"

    onIsOpenChanged: {
        if (isOpen) {
            hoveredLabel = ""
            focusIndex = 0
            pendingAction = ""
            refresh()
        }
    }

    onVisibleActionsChanged: {
        if (focusIndex >= visibleActions.length)
            focusIndex = 0
    }

    Connections {
        target: ShellState
        function onScreenLockedChanged() {
            if (ShellState.screenLocked)
                ShellState.closeOverlay()
        }
    }

    // dots SessionWarnings: a running package manager or download warns
    // before logout/reboot (pidof pacman/yay/paru or the pacman lock file).
    Process {
        id: pkgProc
        command: ["bash", "-c", "pidof pacman yay paru >/dev/null 2>&1 || test -e /var/lib/pacman/db.lck"]
        onExited: (exitCode, exitStatus) => {
            root.packageManagerRunning = (exitCode === 0)
        }
    }
    Process {
        id: downloadProc
        command: ["bash", "-c", "pidof curl wget aria2c yt-dlp >/dev/null 2>&1 || ls \"$HOME/Downloads\" 2>/dev/null | grep -qE '\\.crdownload$|\\.part$'"]
        onExited: (exitCode, exitStatus) => {
            root.downloadRunning = (exitCode === 0)
        }
    }
    // Hibernate needs a hibernation-capable target: the kernel exposes `disk`
    // in /sys/power/state and a real (non-zram) swap exists (D-32).
    Process {
        id: hibernationProc
        command: ["bash", "-c", "grep -qw disk /sys/power/state 2>/dev/null && awk 'NR > 1 && $1 !~ /zram/ { n++ } END { exit !n }' /proc/swaps"]
        onExited: (exitCode, exitStatus) => {
            root.hibernateAvailable = (exitCode === 0)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Tokens.withAlpha(Theme.c.colLayer0Base,
            Theme.isDark ? Tokens.sessionOverlayAlphaDark : Tokens.sessionOverlayAlphaLight)

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeOverlay()
        }
    }

    ColumnLayout {
        id: contentColumn
        anchors.centerIn: parent
        spacing: Tokens.sessionGap

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: "Session"
                color: Theme.c.colOnLayer0
                font.family: Tokens.fontTitle
                font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                font.weight: Tokens.weightTitle
                textFormat: Text.PlainText
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: "Arrow keys to navigate, Enter to select\nEsc or click anywhere to cancel"
                color: Theme.c.colOnLayer0
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
        }

        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: Tokens.sessionGridColumns
            columnSpacing: Tokens.sessionGap
            rowSpacing: Tokens.sessionGap

            Repeater {
                id: tileRepeater
                model: root.visibleActions

                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    required property int index

                    readonly property bool focused: root.isOpen && root.pendingAction === "" && root.focusIndex === index
                    readonly property bool highlighted: focused || tileMouse.containsMouse

                    focus: focused
                    width: Tokens.sessionActionSize
                    height: Tokens.sessionActionSize
                    radius: highlighted ? width / 2 : Tokens.radiusVeryLarge
                    color: highlighted ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

                    Behavior on radius {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }
                    onFocusedChanged: {
                        if (focused)
                            root.ensureFocus(index)
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: tile.modelData.icon
                        size: Tokens.sessionActionIconSize
                        color: tile.highlighted ? Theme.c.colOnPrimary : Theme.c.colOnLayer0
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.hoveredLabel = tile.modelData.label
                        onExited: {
                            if (root.hoveredLabel === tile.modelData.label)
                                root.hoveredLabel = ""
                        }
                        onClicked: {
                            root.focusIndex = tile.index
                            root.requestAction(tile.modelData.id)
                        }
                    }

                    Keys.onReturnPressed: root.requestAction(tile.modelData.id)
                    Keys.onEnterPressed: root.requestAction(tile.modelData.id)
                    Keys.onSpacePressed: root.requestAction(tile.modelData.id)
                    Keys.onEscapePressed: ShellState.closeOverlay()
                    Keys.onLeftPressed: root.focusTile(tile.index - 1)
                    Keys.onRightPressed: root.focusTile(tile.index + 1)
                    Keys.onUpPressed: root.focusTile(tile.index - Tokens.sessionGridColumns)
                    Keys.onDownPressed: root.focusTile(tile.index + Tokens.sessionGridColumns)
                }
            }
        }

        DescriptionPill {
            Layout.alignment: Qt.AlignHCenter
            text: root.subtitle
        }
    }

    ColumnLayout {
        anchors {
            top: contentColumn.bottom
            topMargin: Tokens.sessionWarningGap
            horizontalCenter: contentColumn.horizontalCenter
        }
        spacing: Tokens.sessionWarningGap

        DescriptionPill {
            Layout.alignment: Qt.AlignHCenter
            visible: root.downloadRunning && root.pendingAction === ""
            text: "There might be a download in progress. Check your Downloads folder."
            pillColor: Theme.c.colErrorContainer
            textColor: Theme.c.colOnErrorContainer
        }
        DescriptionPill {
            Layout.alignment: Qt.AlignHCenter
            visible: root.packageManagerRunning && root.pendingAction === ""
            text: "Your package manager is running"
            pillColor: Theme.c.colErrorContainer
            textColor: Theme.c.colOnErrorContainer
        }
    }

    // --- Confirmation dialog (D-41, D-182, D-335) ----------------------------
    // Focus starts on Cancel; Left/Right/Tab switch, Enter/Space activates, Esc
    // or a click outside returns to the grid.
    WindowDialog {
        id: confirmDialog
        anchors.fill: parent
        show: root.pendingAction !== ""
        centered: true
        danger: root.hasWarning
        icon: root.actionIcon(root.shownAction)
        title: root.actionLabel(root.shownAction) + "?"
        text: root.confirmText(root.shownAction)
        onDismiss: root.cancelConfirmation()

        DialogWarning {
            visible: root.packageManagerRunning
            icon: "deployed_code_update"
            text: "Your package manager is running. Stopping it now can break the system."
        }
        DialogWarning {
            visible: root.downloadRunning
            icon: "downloading"
            text: "There might be a download in progress."
        }

        actions: [
            DialogButton {
                variant: "tonal"
                buttonText: "Cancel"
                onClicked: root.cancelConfirmation()
            },
            DialogButton {
                variant: "filled"
                danger: root.hasWarning
                buttonText: root.actionLabel(root.shownAction)
                onClicked: root.performAction(root.pendingAction)
            }
        ]
    }

    component DialogWarning: Rectangle {
        id: warning
        property alias icon: warningIcon.name
        property alias text: warningText.text

        Layout.fillWidth: true
        implicitHeight: warningRow.implicitHeight + Tokens.gapMedium * 2
        radius: Tokens.radiusSmall
        color: Theme.c.colErrorContainer

        RowLayout {
            id: warningRow
            anchors {
                left: parent.left
                right: parent.right
                margins: Tokens.gapLarge
                verticalCenter: parent.verticalCenter
            }
            spacing: Tokens.gapMedium

            Icon {
                id: warningIcon
                size: Tokens.iconSize
                color: Theme.c.colOnErrorContainer
            }
            StyledText {
                id: warningText
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.c.colOnErrorContainer
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            }
        }
    }

    component DescriptionPill: Rectangle {
        id: pill
        property string text
        property color pillColor: Theme.c.colTooltip
        property color textColor: Theme.c.colOnTooltip

        visible: pill.text !== ""
        clip: true
        radius: Tokens.radiusNormal
        color: pill.pillColor
        implicitHeight: pillText.implicitHeight + 2 * Tokens.sessionSubtitlePad
        implicitWidth: pillText.implicitWidth + 2 * Tokens.sessionSubtitlePadX

        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }

        Text {
            id: pillText
            anchors.centerIn: parent
            text: pill.text
            color: pill.textColor
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
