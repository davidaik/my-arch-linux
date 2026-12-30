import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "shared"
import "shared/Tokens.js" as Tokens

// Util buttons in the bar's right group (D-170 — dots-hyprland UtilButtons):
// 26 px circular buttons with 17 px colOnLayer2 icons and 4 px spacing.
// Enabled actions: screenshot region, screen recording toggle, dark/light
// toggle and the power-profile cycle (the dots default keyboard toggle is not
// offered because the OSK was skipped — D-50).
Item {
    id: root

    // Vertical mode for the left/right bar (D-195): one button per row.
    property bool vertical: false

    implicitWidth: vertical ? gridLayout.implicitWidth
        : gridLayout.implicitWidth + Tokens.barUtilGap * 2
    implicitHeight: vertical ? gridLayout.implicitHeight + Tokens.barUtilGap * 2
        : gridLayout.implicitHeight

    readonly property string home: String(Quickshell.env("HOME") || "")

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
            implicitWidth: Tokens.barUtilSize
            implicitHeight: Tokens.barUtilSize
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
            implicitWidth: Tokens.barUtilSize
            implicitHeight: Tokens.barUtilSize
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
            implicitWidth: Tokens.barUtilSize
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
