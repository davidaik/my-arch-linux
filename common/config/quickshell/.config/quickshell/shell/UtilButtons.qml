import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "shared"
import "shared/Tokens.js" as Tokens

// Util buttons in the bar's status group (D-170, D-309 — dots-hyprland UtilButtons):
// 26 px circular buttons with 17 px colOnLayer2 icons and 4 px spacing.
// Actions: screenshot region, screen recording, colour picker (`hyprpicker -a`),
// mic mute toggle (`wpctl set-mute @DEFAULT_SOURCE@ toggle`), dark/light toggle
// and the power-profile cycle. Each is shown or hidden from the Bar settings
// page (SETTINGS-2, D-197 — dots bar.utilButtons). The keyboard toggle is
// not offered because the on-screen keyboard was skipped (D-50).
Item {
    id: root

    // Vertical mode for the left/right bar (D-195): one button per row.
    property bool vertical: false

    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool micMuted: source && source.audio
        ? !!source.audio.muted : false
    readonly property bool anyVisible: ShellSettings.barUtilShowScreenSnip
        || ShellSettings.barUtilShowScreenRecord
        || ShellSettings.barUtilShowColorPicker
        || ShellSettings.barUtilShowMicToggle
        || ShellSettings.barUtilShowDarkModeToggle
        || ShellSettings.barUtilShowPerformanceProfileToggle

    visible: anyVisible
    implicitWidth: vertical ? gridLayout.implicitWidth
        : gridLayout.implicitWidth + Tokens.barUtilGap * 2
    implicitHeight: vertical ? gridLayout.implicitHeight + Tokens.barUtilGap * 2
        : gridLayout.implicitHeight

    readonly property string home: String(Quickshell.env("HOME") || "")

    PwObjectTracker {
        objects: root.source ? [root.source] : []
    }

    function cycleProfile() {
        if (PowerProfiles.hasPerformanceProfile) {
            switch (PowerProfiles.profile) {
            case PowerProfile.PowerSaver:
                PowerProfiles.profile = PowerProfile.Balanced
                break
            case PowerProfile.Balanced:
                PowerProfiles.profile = PowerProfile.Performance
                break
            case PowerProfile.Performance:
                PowerProfiles.profile = PowerProfile.PowerSaver
                break
            }
        } else {
            PowerProfiles.profile = PowerProfiles.profile === PowerProfile.Balanced
                ? PowerProfile.PowerSaver : PowerProfile.Balanced
        }
    }

    function profileIcon() {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return "energy_savings_leaf"
        case PowerProfile.Performance:
            return "local_fire_department"
        default:
            return "airwave"
        }
    }

    GridLayout {
        id: gridLayout
        anchors.centerIn: parent
        columns: root.vertical ? 1 : -1
        columnSpacing: Tokens.barUtilGap
        rowSpacing: Tokens.barUtilGap

        BarButton {
            visible: ShellSettings.barUtilShowScreenSnip
            implicitWidth: Tokens.barUtilSize
            implicitHeight: Tokens.barUtilSize
            radius: Tokens.radiusSmall
            Layout.alignment: Qt.AlignVCenter
            onClicked: Quickshell.execDetached(["bash",
                root.home + "/.config/hypr/scripts/screenshot.sh", "region"])

            Icon {
                anchors.centerIn: parent
                name: "screenshot_region"
                size: Tokens.barUtilIconSize
                fill: 1
                color: Theme.c.colOnLayer2
            }
        }

        BarButton {
            visible: ShellSettings.barUtilShowScreenRecord
            implicitWidth: Tokens.barUtilSize
            implicitHeight: Tokens.barUtilSize
            radius: Tokens.radiusSmall
            Layout.alignment: Qt.AlignVCenter
            toggled: ShellState.recording
            onClicked: ShellState.toggleRecording()

            Icon {
                anchors.centerIn: parent
                name: ShellState.recording ? "stop_circle" : "videocam"
                size: Tokens.barUtilIconSize
                fill: 1
                color: ShellState.recording
                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer2
            }
        }

        BarButton {
            visible: ShellSettings.barUtilShowColorPicker
            implicitWidth: Tokens.barUtilSize
            radius: Tokens.radiusSmall
            implicitHeight: Tokens.barUtilSize
            Layout.alignment: Qt.AlignVCenter
            onClicked: Quickshell.execDetached(["hyprpicker", "-a"])

            Icon {
                anchors.centerIn: parent
                name: "colorize"
                size: Tokens.barUtilIconSize
                fill: 1
                color: Theme.c.colOnLayer2
            }
        }

        BarButton {
            visible: ShellSettings.barUtilShowMicToggle
            implicitWidth: Tokens.barUtilSize
            radius: Tokens.radiusSmall
            implicitHeight: Tokens.barUtilSize
            Layout.alignment: Qt.AlignVCenter
            toggled: root.micMuted
            onClicked: Quickshell.execDetached(["wpctl", "set-mute",
                "@DEFAULT_SOURCE@", "toggle"])

            Icon {
                anchors.centerIn: parent
                name: root.micMuted ? "mic_off" : "mic"
                size: Tokens.barUtilIconSize
                fill: 0
                color: root.micMuted
                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer2
            }
        }

        BarButton {
            visible: ShellSettings.barUtilShowDarkModeToggle
            implicitWidth: Tokens.barUtilSize
            radius: Tokens.radiusSmall
            implicitHeight: Tokens.barUtilSize
            Layout.alignment: Qt.AlignVCenter
            onClicked: ShellState.setDark(!Theme.isDark)

            Icon {
                anchors.centerIn: parent
                name: Theme.isDark ? "light_mode" : "dark_mode"
                size: Tokens.barUtilIconSize
                fill: 0
                color: Theme.c.colOnLayer2
            }
        }

        BarButton {
            visible: ShellSettings.barUtilShowPerformanceProfileToggle
            radius: Tokens.radiusSmall
            implicitWidth: Tokens.barUtilSize
            implicitHeight: Tokens.barUtilSize
            Layout.alignment: Qt.AlignVCenter
            onClicked: root.cycleProfile()

            Icon {
                anchors.centerIn: parent
                name: root.profileIcon()
                size: Tokens.barUtilIconSize
                fill: 0
                color: Theme.c.colOnLayer2
            }
        }
    }
}
