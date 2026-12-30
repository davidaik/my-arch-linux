import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// OSD popups (OSD-1…3, KEYS-3): bottom-centre overlay on the active monitor
// showing volume, microphone mute or brightness changes triggered by the
// hardware/media keys (hyprland/scripts/media-keys.sh calls
// `qs -c shell ipc call shell osd <volume|mic|brightness>`). Icon, level bar
// and percentage; dismisses ~1.5 s after the last change; repeated changes
// update it in place; appears above fullscreen apps (layer Overlay) and never
// takes focus (keyboardFocus None).
PanelWindow {
    id: root

    property string kind: "volume"
    property bool osdVisible: false
    property real level: 0
    property bool muted: false
    property string label: "0%"
    property string title: "Volume"
    property string iconName: "volume_up"
    property bool rotateIcon: false
    property bool scaleIcon: false
    property bool pendingQuery: false
    // Message-only mode (SETTINGS-2, D-196): title + text, no level bar.
    property bool messageMode: false
    property string messageText: ""

    function queryCommand() {
        if (kind === "brightness")
            // Dots Brightness.qml reads brightnessctl g / m instead of the
            // -m machine line, whose field order differs across versions
            // (D-176). Two lines: current, then max.
            return "brightnessctl g 2>/dev/null; brightnessctl m 2>/dev/null"
        if (kind === "mic")
            return "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null"
        return "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null"
    }

    function show(kindName) {
        messageMode = false
        messageText = ""
        kind = kindName
        osdVisible = true
        hideTimer.restart()
        if (queryProc.running) {
            pendingQuery = true
            return
        }
        queryProc.command = ["sh", "-c", queryCommand()]
        queryProc.running = true
    }

    function parse(text) {
        var raw = String(text || "").trim()
        if (kind === "brightness") {
            // "<current>\n<max>" from brightnessctl g / m (dots Brightness.qml,
            // D-176). The old `-m` parse read the percent field as max, which
            // pinned the OSD at 100 %.
            var vals = raw.split(/\s+/)
            if (vals.length < 2)
                return
            var cur = parseFloat(vals[0])
            var max = parseFloat(vals[1])
            if (isNaN(cur) || !(max > 0))
                return
            level = Math.max(0, Math.min(1, cur / max))
            muted = false
            label = Math.round(level * 100) + "%"
            // Dots BrightnessIndicator: light_mode symbol that scales and
            // rotates with the level (no brightness_5/7 icons).
            title = "Brightness"
            iconName = "light_mode"
            rotateIcon = true
            scaleIcon = true
            return
        }
        // wpctl get-volume: "Volume: 0.50" or "Volume: 0.50 [MUTED]"
        var m = raw.match(/Volume:\s*([0-9.]+)/)
        if (!m)
            return
        var vol = parseFloat(m[1])
        if (isNaN(vol))
            vol = 0
        level = Math.max(0, Math.min(1, vol))
        muted = raw.indexOf("[MUTED]") >= 0
        label = Math.round(level * 100) + "%"
        if (kind === "mic") {
            title = "Microphone"
            iconName = muted ? "mic_off" : "mic"
        } else {
            title = "Volume"
            iconName = muted ? "volume_off" : "volume_up"
        }
        rotateIcon = false
        scaleIcon = false
    }

    function showMessage(title, text) {
        messageMode = true
        kind = "message"
        root.title = String(title || "")
        messageText = String(text || "")
        label = ""
        iconName = "lock"
        rotateIcon = false
        scaleIcon = false
        osdVisible = true
        hideTimer.restart()
    }

    Connections {
        target: ShellState
        function onOsdRequested(kindName) {
            root.show(kindName)
        }
        function onOsdMessageRequested(title, text) {
            root.showMessage(title, text)
        }
    }

    Timer {
        id: hideTimer
        // OSD timeout setting (dots osd.timeout, D-205).
        interval: ShellSettings.osdTimeout
        repeat: false
        onTriggered: root.osdVisible = false
    }

    Process {
        id: queryProc
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(this.text)
        }
        onExited: {
            if (root.pendingQuery) {
                root.pendingQuery = false
                queryProc.command = ["sh", "-c", root.queryCommand()]
                queryProc.running = true
            }
        }
    }

    screen: ShellState.activeScreen
    visible: osdVisible
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-osd"

    // Dots OsdValueIndicator: pill on layer 0 inside an elevation margin, icon
    // box on the left, name + value row over a dots progress bar on the right.
    Item {
        id: indicator
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.osdBottomMargin + Tokens.osdElevationMargin
        width: Tokens.osdWidth
        height: Math.max(Tokens.osdHeight,
            osdColumn.implicitHeight + Tokens.osdPadV * 2)
        opacity: root.osdVisible ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects); easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusFull
            color: Theme.c.colLayer0
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.osdPadLeft
                anchors.rightMargin: Tokens.osdPadRight
                anchors.topMargin: Tokens.osdPadV
                anchors.bottomMargin: Tokens.osdPadV
                spacing: Tokens.osdContentGap

                Item {
                    Layout.preferredWidth: Tokens.osdIconBox
                    Layout.preferredHeight: Tokens.osdIconBox
                    Layout.alignment: Qt.AlignVCenter

                    Icon {
                        anchors.centerIn: parent
                        name: root.iconName
                        size: Tokens.osdIconSize
                            + (root.scaleIcon ? Tokens.osdIconScale * root.level : 0)
                        rotation: root.rotateIcon ? 180 * root.level : 0
                        color: Theme.c.colOnLayer0

                        Behavior on size {
                            NumberAnimation {
                                duration: Theme.motion(Tokens.durationEnter)
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on rotation {
                            NumberAnimation {
                                duration: Theme.motion(Tokens.durationEnter)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                ColumnLayout {
                    id: osdColumn
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Tokens.osdColumnGap

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.gapSmall

                        Text {
                            Layout.fillWidth: true
                            text: root.title
                            color: Theme.c.colOnLayer0
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }

                        Text {
                            visible: !root.messageMode
                            text: root.label
                            color: Theme.c.colOnLayer0
                            font.family: Tokens.fontNumbers
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }

                    Text {
                        visible: root.messageMode
                        Layout.fillWidth: true
                        text: root.messageText
                        elide: Text.ElideRight
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }

                    // Dots StyledProgressBar: primary fill, secondary-container
                    // remaining pill with a gap and a stop dot at the right.
                    Item {
                        visible: !root.messageMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: Tokens.progressBarHeight

                        Rectangle {
                            anchors.left: parent.left
                            width: parent.width * root.level
                            height: parent.height
                            radius: height / 2
                            color: Theme.c.colPrimary
                        }
                        Rectangle {
                            anchors.right: parent.right
                            width: Math.max(0, (1 - root.level) * parent.width
                                - Tokens.progressBarGap)
                            height: parent.height
                            radius: height / 2
                            color: Theme.c.colSecondaryContainer
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: Tokens.progressBarDot
                            height: Tokens.progressBarDot
                            radius: height / 2
                            color: Theme.c.colPrimary
                        }
                    }
                }
            }
        }
    }
}
