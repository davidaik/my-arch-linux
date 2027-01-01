//@ pragma ShellId greeter
//
// Quickshell greeter — Phase 5 (LOGIN-1…10, D-04, D-07, D-41, D-50).
//
// Runs as the `greeter` user inside cage (kiosk Wayland compositor, D-104) with
// greetd's GREETD_SOCK in the environment. Quickshell's greetd module
// (Quickshell.Services.Greetd) speaks the greetd IPC protocol: createSession()
// starts PAM authentication, respond() answers PAM prompts, launch() hands the
// selected session to greetd and exits (greetd then starts the session).
//
// UI follows the design system static dark baseline (Tokens.js): hostname
// branding, user selection, password entry, session selector and power actions.
// No on-screen keyboard (D-50). Keyboard-only (type, Tab/arrows, Enter), mouse
// and touch all work.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import "shared/Tokens.js" as Tokens

ShellRoot {
    id: root

    // --- Users (/etc/passwd, uid 1000…59999, login shell) -------------------
    property var users: []
    property int userIndex: 0
    readonly property string currentUserName: users.length > 0 && userIndex >= 0 && userIndex < users.length
        ? String(users[userIndex]) : ""

    // --- Authentication state -------------------------------------------------
    property string hostname: "arch"
    property string errorMessage: ""
    property string infoMessage: ""
    property bool busy: false
    property bool launching: false
    property bool promptReady: false
    property string pendingPassword: ""

    // --- Sessions (installed Wayland .desktop entries) ------------------------
    property var sessions: []
    property int sessionIndex: 0
    readonly property var currentSession: sessions.length > 0 && sessionIndex >= 0 && sessionIndex < sessions.length
        ? sessions[sessionIndex] : null

    // --- Power confirmation dialog ("" = closed) -----------------------------
    property string confirmAction: ""
    // Keeps the dialog text while it closes.
    property string shownAction: ""

    // --- Helpers ---------------------------------------------------------------

    function cleanHostname(text) {
        var h = String(text || "").trim().split("\n")[0].trim()
        return h.length > 0 ? h : "arch"
    }

    function parseUsersText(text) {
        var out = []
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (line === "" || line.charAt(0) === "#")
                continue
            var parts = line.split(":")
            if (parts.length < 7)
                continue
            var name = parts[0]
            var uid = parseInt(parts[2], 10)
            var shell = parts[6]
            if (isNaN(uid) || uid < 1000 || uid >= 60000)
                continue
            if (name === "greeter" || name === "nobody")
                continue
            if (/(nologin|false)$/.test(shell))
                continue
            out.push(name)
        }
        return out
    }

    function refreshUsers(text) {
        var parsed = parseUsersText(text)
        var current = currentUserName
        users = parsed
        if (parsed.length === 0) {
            userIndex = 0
            return
        }
        var keep = parsed.indexOf(current)
        userIndex = keep >= 0 ? keep : 0
    }

    function selectUser(index) {
        if (users.length === 0 || launching)
            return
        var next = ((index % users.length) + users.length) % users.length
        if (next === userIndex)
            return
        userIndex = next
        restartAuth()
    }

    function resetAuthState() {
        busy = false
        launching = false
        promptReady = false
        pendingPassword = ""
    }

    function restartAuth() {
        passwordField.text = ""
        errorMessage = ""
        infoMessage = ""
        resetAuthState()
        // Cancel an authentication in flight, but never create the next
        // session right away: Quickshell 0.3.2 reads the reply to
        // cancel_session ("success") as authentication success while a new
        // session is being created, and launches the session before PAM has
        // asked for the password — greetd then answers "session is not
        // ready" (D-109). The next submit creates the session.
        if (Greetd.state !== GreetdState.Inactive)
            Greetd.cancelSession()
        passwordField.forceActiveFocus()
    }

    function submit() {
        if (busy || launching)
            return
        if (!Greetd.available) {
            errorMessage = "Greetd is not available"
            return
        }
        if (currentUserName === "") {
            errorMessage = "No user account found"
            return
        }
        var pw = passwordField.text
        if (pw.length === 0) {
            errorMessage = "Enter your password"
            passwordField.forceActiveFocus()
            return
        }
        errorMessage = ""
        infoMessage = ""
        busy = true
        passwordField.text = ""
        if (promptReady) {
            promptReady = false
            Greetd.respond(pw)
        } else if (Greetd.state === GreetdState.ReadyToLaunch) {
            launchSession()
        } else if (Greetd.state === GreetdState.Inactive) {
            // Every attempt creates its own short-lived greetd session: no
            // session is left behind after a failure and no cancel reply is
            // ever in flight when a session is created (D-109). The typed
            // password is answered as soon as PAM asks for it.
            pendingPassword = pw
            Greetd.createSession(currentUserName)
        } else {
            // Authenticating: PAM's prompt is on its way — answer it then.
            pendingPassword = pw
        }
    }

    function friendlyError(message) {
        var m = String(message || "").trim()
        var lower = m.toLowerCase()
        if (m === "" || lower.indexOf("authentication") >= 0 || lower.indexOf("pam_") >= 0)
            return "Wrong password — try again"
        if (lower.indexOf("session is not ready") >= 0
            || lower.indexOf("no session under configuration") >= 0
            || lower.indexOf("no pending question") >= 0
            || lower.indexOf("session not active") >= 0
            || lower.indexOf("already being configured") >= 0
            || lower.indexOf("unable to send message") >= 0)
            return "Login failed — try again"
        return m
    }

    // Desktop Entry Exec tokenizer: respects double quotes, drops field codes.
    function parseExec(execLine) {
        var out = []
        var cur = ""
        var inQuote = false
        var s = String(execLine || "")
        for (var i = 0; i < s.length; i++) {
            var c = s.charAt(i)
            if (c === '"') {
                inQuote = !inQuote
                continue
            }
            if (!inQuote && /\s/.test(c)) {
                if (cur !== "") {
                    out.push(cur)
                    cur = ""
                }
                continue
            }
            cur += c
        }
        if (cur !== "")
            out.push(cur)
        var cleaned = []
        for (var j = 0; j < out.length; j++) {
            var tok = out[j]
            if (tok === "%f" || tok === "%F" || tok === "%u" || tok === "%U"
                || tok === "%i" || tok === "%c" || tok === "%k")
                continue
            cleaned.push(tok)
        }
        return cleaned
    }

    function parseSessionsText(text) {
        var entries = []
        var blocks = String(text || "").split(/^FILE:/m)
        for (var i = 0; i < blocks.length; i++) {
            var block = blocks[i]
            if (block.trim() === "")
                continue
            var nl = block.indexOf("\n")
            if (nl < 0)
                continue
            var path = block.substring(0, nl).trim()
            var body = block.substring(nl + 1)
            var inEntry = false
            var e = { path: path, id: "", name: "", exec: "", desktopNames: "", hidden: false, noDisplay: false }
            var lines = body.split("\n")
            for (var j = 0; j < lines.length; j++) {
                var line = lines[j].trim()
                if (line === "" || line.charAt(0) === "#")
                    continue
                if (line.charAt(0) === "[") {
                    inEntry = (line === "[Desktop Entry]")
                    continue
                }
                if (!inEntry)
                    continue
                var eq = line.indexOf("=")
                if (eq < 0)
                    continue
                var key = line.substring(0, eq).trim()
                var val = line.substring(eq + 1).trim()
                if (key === "Name")
                    e.name = val
                else if (key === "Exec")
                    e.exec = val
                else if (key === "DesktopNames")
                    e.desktopNames = val
                else if (key === "Type")
                    e.type = val
                else if (key === "Hidden")
                    e.hidden = (val === "true")
                else if (key === "NoDisplay")
                    e.noDisplay = (val === "true")
            }
            if (e.hidden || e.noDisplay)
                continue
            if (e.type && e.type !== "Application")
                continue
            if (e.name === "" || e.exec === "")
                continue
            var base = path.substring(path.lastIndexOf("/") + 1)
            if (base.slice(-8) === ".desktop")
                base = base.slice(0, -8)
            e.id = base
            if (e.desktopNames === "")
                e.desktopNames = e.name.replace(/\s+/g, "")
            // D-235: only Hyprland is used on this machine — hide KDE/Plasma
            // sessions (plasma.desktop is shipped by plasma-workspace, pulled
            // in by plasma-integration for the Qt/KDE app theming, D-187) so
            // login offers Hyprland only.
            if (e.id === "plasma" || e.id === "plasmawayland"
                || String(e.desktopNames).split(";").indexOf("KDE") >= 0)
                continue
            entries.push(e)
        }
        return entries
    }

    function loadSessions(text) {
        var parsed = parseSessionsText(text)
        if (parsed.length === 0) {
            // Fallback so the greeter can still start the session if the
            // directory listing failed.
            parsed = [{ path: "", id: "hyprland", name: "Hyprland", exec: "/usr/bin/start-hyprland",
                        desktopNames: "Hyprland", hidden: false, noDisplay: false }]
        }
        var preferred = 0
        for (var i = 0; i < parsed.length; i++) {
            var e = parsed[i]
            if (e.id === "hyprland" || e.name === "Hyprland"
                || String(e.desktopNames).indexOf("Hyprland") >= 0) {
                preferred = i
                break
            }
        }
        sessions = parsed
        sessionIndex = preferred
    }

    function selectSession(index) {
        if (sessions.length === 0)
            return
        sessionIndex = ((index % sessions.length) + sessions.length) % sessions.length
    }

    function launchSession() {
        if (!currentSession || launching)
            return
        launching = true
        busy = true
        var cmd = parseExec(currentSession.exec)
        if (cmd.length === 0) {
            launching = false
            busy = false
            errorMessage = "The selected session has no command"
            return
        }
        var desktop = String(currentSession.desktopNames || currentSession.name).split(";")[0]
        var env = [
            "XDG_SESSION_TYPE=wayland",
            "XDG_SESSION_DESKTOP=" + String(currentSession.id || desktop),
            "XDG_CURRENT_DESKTOP=" + desktop
        ]
        Greetd.launch(cmd, env)
    }

    function powerTitle(action) {
        if (action === "suspend")
            return "Suspend"
        if (action === "reboot")
            return "Restart"
        return "Shut down"
    }

    function powerText(action) {
        if (action === "suspend")
            return "The system will suspend."
        if (action === "reboot")
            return "The system will restart."
        return "The system will power off."
    }

    function powerIcon(action) {
        return action === "suspend" ? "pause_circle"
            : action === "reboot" ? "restart_alt" : "power_settings_new"
    }

    function requestPower(action) {
        shownAction = action
        confirmAction = action
    }

    function closeConfirm() {
        confirmAction = ""
        passwordField.forceActiveFocus()
    }

    function runPower() {
        var action = confirmAction
        confirmAction = ""
        if (action === "suspend")
            Quickshell.execDetached(["systemctl", "suspend"])
        else if (action === "reboot")
            Quickshell.execDetached(["systemctl", "reboot"])
        else if (action === "poweroff")
            Quickshell.execDetached(["systemctl", "poweroff"])
    }

    // --- Inputs ----------------------------------------------------------------

    FileView {
        id: hostnameFile
        path: "/etc/hostname"
        blockLoading: true
        watchChanges: true
        onFileChanged: {
            reload()
            root.hostname = root.cleanHostname(hostnameFile.text())
        }
        onLoaded: root.hostname = root.cleanHostname(hostnameFile.text())
    }

    FileView {
        id: passwdFile
        path: "/etc/passwd"
        blockLoading: true
        watchChanges: true
        onFileChanged: {
            reload()
            root.refreshUsers(passwdFile.text())
        }
        onLoaded: root.refreshUsers(passwdFile.text())
    }

    Process {
        id: sessionsProcess
        running: true
        command: [
            "sh", "-c",
            "for d in /usr/share/wayland-sessions /usr/local/share/wayland-sessions; do " +
            "[ -d \"$d\" ] || continue; " +
            "for f in \"$d\"/*.desktop; do " +
            "[ -f \"$f\" ] || continue; " +
            "tryexec=$(sed -n 's/^TryExec=//p' \"$f\" | head -n 1); " +
            "if [ -n \"$tryexec\" ] && ! command -v \"$tryexec\" >/dev/null 2>&1; then continue; fi; " +
            "printf 'FILE:%s\\n' \"$f\"; cat \"$f\"; printf '\\n'; " +
            "done; done"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.loadSessions(this.text)
        }
    }

    // --- greetd IPC --------------------------------------------------------------

    Connections {
        target: Greetd

        function onAuthMessage(message, isError, responseRequired, echoResponse) {
            if (isError) {
                if (message && message.length > 0)
                    root.errorMessage = message
                return
            }
            if (responseRequired) {
                root.promptReady = true
                if (root.pendingPassword !== "") {
                    var pw = root.pendingPassword
                    root.pendingPassword = ""
                    root.promptReady = false
                    Greetd.respond(pw)
                }
            }
        }

        function onAuthFailure(message) {
            root.resetAuthState()
            passwordField.text = ""
            root.errorMessage = root.friendlyError(message)
            passwordField.forceActiveFocus()
        }

        function onReadyToLaunch() {
            root.launchSession()
        }

        function onError(message) {
            var m = String(message || "")
            // After a failed authentication Quickshell 0.3.2 sends
            // cancel_session; greetd's PAM session worker has already exited,
            // so greetd fails to forward the cancel and replies
            // "unable to send message: Connection refused (os error 111)".
            // That is the cancellation, not the login — keep the inline
            // "Wrong password" error (D-111).
            if (m.indexOf("unable to send message") >= 0)
                return
            root.resetAuthState()
            passwordField.text = ""
            root.errorMessage = root.friendlyError(m)
            passwordField.forceActiveFocus()
        }

        function onStateChanged() {
            // Safety net: a session greetd dropped must not leave the form
            // stuck on "Signing in…" — the next submit starts a new one.
            if (Greetd.state === GreetdState.Inactive && root.busy && !root.launching)
                root.busy = false
        }
    }

    Component.onCompleted: {
        root.hostname = root.cleanHostname(hostnameFile.text())
        root.refreshUsers(passwdFile.text())
        if (!Greetd.available)
            root.infoMessage = "Greetd is not available — this greeter must be started by greetd."
        Qt.callLater(function() { passwordField.forceActiveFocus() })
    }

    // --- Window ------------------------------------------------------------------

    FloatingWindow {
        id: window

        visible: true
        fullscreen: true
        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        implicitWidth: screen ? screen.width : 1280
        implicitHeight: screen ? screen.height : 720
        color: Tokens.colBackground
        title: "Sign in"

        // Background: dark surface gradient with two soft palette glows.
        Rectangle {
            anchors.fill: parent
            color: Tokens.colBackground
            gradient: Gradient {
                GradientStop { position: 0.0; color: Tokens.colSurfaceContainerLowest }
                GradientStop { position: 0.55; color: Tokens.colSurface }
                GradientStop { position: 1.0; color: Tokens.colSurfaceContainerHigh }
            }
        }

        Rectangle {
            width: window.width * 0.55
            height: width
            radius: width / 2
            x: -width * 0.2
            y: -height * 0.35
            color: Tokens.colPrimaryGlow
        }

        Rectangle {
            width: window.width * 0.45
            height: width
            radius: width / 2
            x: window.width - width * 0.7
            y: window.height - height * 0.7
            color: Tokens.colSecondaryGlow
        }

        // --- Login card ----------------------------------------------------------

        Rectangle {
            id: card

            width: Math.min(Tokens.cardWidth, window.width - Tokens.gapHuge * 2)
            height: cardColumn.implicitHeight + Tokens.cardPadding * 2
            anchors.centerIn: parent
            radius: Tokens.radiusVeryLarge
            color: Tokens.colLayer0
            border.width: 1
            border.color: Tokens.colLayer0Border

            opacity: 0
            NumberAnimation on opacity {
                to: 1
                duration: Tokens.durationEnter
                easing.type: Easing.OutCubic
                running: true
            }

            ColumnLayout {
                id: cardColumn
                anchors.fill: parent
                anchors.margins: Tokens.cardPadding
                spacing: Tokens.gapLarge

                // Branding: hostname + welcome
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapMedium

                    Rectangle {
                        Layout.preferredWidth: Tokens.touchTarget
                        Layout.preferredHeight: Tokens.touchTarget
                        radius: Tokens.radiusSmall
                        color: Tokens.colPrimaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: "computer"
                            size: Tokens.iconSizeLarge
                            color: Tokens.colOnPrimaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: root.hostname
                            elide: Text.ElideRight
                            color: Tokens.colOnLayer0
                            font.family: Tokens.fontTitle
                            font.pixelSize: Tokens.fontSizeHuge
                            font.weight: Tokens.weightTitle
                        }

                        Text {
                            text: "Sign in to continue"
                            color: Tokens.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Tokens.fontSizeSmallie
                            font.weight: Tokens.weightBody
                        }
                    }
                }

                // User selection (focusable and clickable when several users)
                Rectangle {
                    id: userBox
                    Layout.fillWidth: true
                    implicitHeight: Tokens.touchTarget
                    radius: Tokens.radiusSmall
                    color: Tokens.colLayer1
                    border.width: activeFocus ? 2 : 1
                    border.color: activeFocus ? Tokens.colPrimary : Tokens.colLayer1Border
                    activeFocusOnTab: root.users.length > 1

                    Icon {
                        id: userIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        name: "account_circle"
                        size: Tokens.iconSizeLarge
                        color: Tokens.colPrimary
                    }

                    Text {
                        anchors.left: userIcon.right
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.right: userChevron.visible ? userChevron.left : parent.right
                        anchors.rightMargin: Tokens.gapMedium
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.currentUserName !== "" ? root.currentUserName : "No user account found"
                        elide: Text.ElideRight
                        color: root.currentUserName !== "" ? Tokens.colOnLayer1 : Tokens.colError
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeNormal
                        font.weight: Tokens.weightBody
                    }

                    Icon {
                        id: userChevron
                        visible: root.users.length > 1
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        name: "unfold_more"
                        size: Tokens.iconSize
                        color: Tokens.colSubtext
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.users.length > 1
                        hoverEnabled: true
                        cursorShape: root.users.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            userBox.forceActiveFocus()
                            root.selectUser(root.userIndex + 1)
                        }
                    }

                    Keys.onReturnPressed: root.selectUser(root.userIndex + 1)
                    Keys.onEnterPressed: root.selectUser(root.userIndex + 1)
                    Keys.onSpacePressed: root.selectUser(root.userIndex + 1)
                    Keys.onLeftPressed: root.selectUser(root.userIndex - 1)
                    Keys.onRightPressed: root.selectUser(root.userIndex + 1)
                    Keys.onUpPressed: root.selectUser(root.userIndex - 1)
                    Keys.onDownPressed: root.selectUser(root.userIndex + 1)
                }

                // Password entry
                Rectangle {
                    id: passwordBox
                    Layout.fillWidth: true
                    implicitHeight: Tokens.touchTarget
                    radius: Tokens.radiusSmall
                    color: Tokens.colLayer1
                    border.width: root.errorMessage !== "" ? 2 : (passwordField.activeFocus ? 2 : 1)
                    border.color: root.errorMessage !== ""
                        ? Tokens.colError
                        : (passwordField.activeFocus ? Tokens.colPrimary : Tokens.colLayer1Border)

                    Behavior on border.color {
                        ColorAnimation { duration: Tokens.durationEffects }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: passwordField.forceActiveFocus()
                    }

                    Icon {
                        id: lockIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.busy ? "hourglass_top" : "lock"
                        size: Tokens.iconSize
                        color: root.errorMessage !== "" ? Tokens.colError : Tokens.colSubtext
                    }

                    // Placeholder: TextInput has no placeholder properties in
                    // Qt Quick (those belong to QtQuick.Controls.TextField),
                    // so a plain Text sits under the input while it is empty.
                    Text {
                        anchors.left: lockIcon.right
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        verticalAlignment: Text.AlignVCenter
                        visible: passwordField.text.length === 0
                        text: root.busy ? "Signing in…" : "Password"
                        color: Tokens.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeNormal
                        font.weight: Tokens.weightBody
                    }

                    TextInput {
                        id: passwordField
                        anchors.left: lockIcon.right
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: !root.busy && !root.launching && Greetd.available
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        selectByMouse: true
                        color: Tokens.colOnLayer1
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeNormal
                        font.weight: Tokens.weightBody
                        onTextEdited: if (root.errorMessage !== "") root.errorMessage = ""
                        onAccepted: root.submit()
                        Keys.onEscapePressed: {
                            passwordField.text = ""
                            root.errorMessage = ""
                        }
                    }
                }

                // Inline error / info line
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall
                    visible: root.errorMessage !== "" || root.infoMessage !== ""

                    Icon {
                        visible: root.errorMessage !== ""
                        name: "error"
                        size: Tokens.iconSize
                        color: Tokens.colError
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.errorMessage !== "" ? root.errorMessage : root.infoMessage
                        color: root.errorMessage !== "" ? Tokens.colError : Tokens.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeSmallie
                        font.weight: Tokens.weightBody
                        wrapMode: Text.WordWrap
                    }
                }

                // Sign in
                GreeterButton {
                    id: signInButton
                    Layout.fillWidth: true
                    primary: true
                    icon: "login"
                    text: root.busy ? "Signing in…" : "Sign in"
                    enabled: !root.busy && !root.launching && Greetd.available && root.users.length > 0
                    onActivated: root.submit()
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Tokens.colOutlineVariant
                }

                // Session selector (LOGIN-4): installed Wayland sessions, Hyprland preselected.
                // D-236: hidden when only one session is available — with KDE/Plasma
                // filtered out and no other compositor installed, only Hyprland remains
                // and there is nothing to choose.
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall
                    visible: root.sessions.length > 1

                    Text {
                        text: "Session"
                        color: Tokens.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeSmaller
                        font.weight: Tokens.weightTitle
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Tokens.gapSmall

                        Repeater {
                            model: root.sessions

                            GreeterButton {
                                text: modelData.name
                                icon: "desktop_windows"
                                selected: index === root.sessionIndex
                                onActivated: root.selectSession(index)
                                Keys.onLeftPressed: root.selectSession(root.sessionIndex - 1)
                                Keys.onRightPressed: root.selectSession(root.sessionIndex + 1)
                            }
                        }
                    }
                }

                // Power actions (LOGIN-6, D-41) — confirmation dialog first
                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.gapSmall

                    GreeterButton {
                        icon: "pause_circle"
                        text: "Suspend"
                        onActivated: root.requestPower("suspend")
                    }

                    GreeterButton {
                        icon: "restart_alt"
                        text: "Restart"
                        onActivated: root.requestPower("reboot")
                    }

                    GreeterButton {
                        icon: "power_settings_new"
                        text: "Shut down"
                        onActivated: root.requestPower("poweroff")
                    }
                }
            }
        }

        // --- Confirmation dialog for power actions ---------------------------------
        // Copy of the confirm type of shell/shared/WindowDialog.qml (D-335),
        // which needs the shell's Theme. Keep the two alike.

        Rectangle {
            id: confirmScrim
            anchors.fill: parent
            visible: opacity > 0
            enabled: root.confirmAction !== ""
            opacity: enabled ? 1 : 0
            color: Tokens.colScrim50

            Behavior on opacity {
                NumberAnimation { duration: Tokens.durationExit }
            }

            onVisibleChanged: {
                if (visible)
                    Qt.callLater(function() { cancelButton.forceActiveFocus() })
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeConfirm()
            }

            Rectangle {
                width: Math.min(Tokens.dialogWidth, parent.width - Tokens.dialogMargin * 2)
                height: confirmColumn.implicitHeight + Tokens.dialogPadding * 2
                anchors.centerIn: parent
                radius: Tokens.dialogRadius
                color: Tokens.colSurfaceContainerHigh
                scale: confirmScrim.enabled ? 1 : Tokens.dialogClosedScale

                Behavior on scale {
                    NumberAnimation {
                        duration: Tokens.durationFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                    }
                }

                MouseArea {
                    // swallow clicks so they do not reach the scrim
                    anchors.fill: parent
                }

                ColumnLayout {
                    id: confirmColumn
                    anchors.fill: parent
                    anchors.margins: Tokens.dialogPadding
                    spacing: Tokens.dialogGap

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Tokens.dialogIconSize + Tokens.dialogIconPad * 2
                        implicitHeight: implicitWidth
                        radius: 20
                        color: Tokens.colSecondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: root.powerIcon(root.shownAction)
                            size: Tokens.dialogIconSize
                            color: Tokens.colOnSecondaryContainer
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.powerTitle(root.shownAction) + "?"
                        color: Tokens.colOnSurface
                        font.family: Tokens.fontTitle
                        font.pixelSize: Tokens.fontSizeHuge
                        font.weight: Tokens.weightTitle
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.powerText(root.shownAction)
                        color: Tokens.colOnSurfaceVariant
                        font.family: Tokens.fontMain
                        font.pixelSize: Tokens.fontSizeSmall
                        font.weight: Tokens.weightBody
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Tokens.dialogPadding - Tokens.dialogGap
                        spacing: Tokens.dialogButtonGap

                        GreeterButton {
                            id: cancelButton
                            tonal: true
                            text: "Cancel"
                            implicitHeight: Tokens.dialogConfirmButtonHeight
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            onActivated: root.closeConfirm()
                            Keys.onEscapePressed: root.closeConfirm()
                            KeyNavigation.tab: confirmButton
                            KeyNavigation.backtab: confirmButton
                            KeyNavigation.right: confirmButton
                            KeyNavigation.left: confirmButton
                        }

                        GreeterButton {
                            id: confirmButton
                            primary: true
                            text: root.powerTitle(root.shownAction)
                            implicitHeight: Tokens.dialogConfirmButtonHeight
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            onActivated: root.runPower()
                            Keys.onEscapePressed: root.closeConfirm()
                            KeyNavigation.tab: cancelButton
                            KeyNavigation.backtab: cancelButton
                            KeyNavigation.right: cancelButton
                            KeyNavigation.left: cancelButton
                        }
                    }
                }
            }
        }
    }
}
