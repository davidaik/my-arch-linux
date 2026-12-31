import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Eye protection dialog — dots-hyprland `NightLightDialog` (D-227, CC-2).
// Shown inside the control center when the Night Light or Anti-flashbang
// toggle's extra action (or right click) is used: Night Light (enable now,
// automatic, intensity), Anti-flashbang (content adjustment shader, brightness
// adjustment), Brightness and Gamma sliders. Brightness/gamma values and
// actions are owned by the control center (ControlCenter.qml) so the dialog
// and the quick sliders edit the same state.
WindowDialog {
    id: root

    property real gamma: 100
    property real brightnessValue: 0
    property bool brightnessAvailable: false

    signal gammaMoved(real value)
    signal brightnessMoved(real value)
    signal brightnessCommitted()

    WindowDialogTitle {
        text: "Eye protection"
    }

    WindowDialogSectionHeader {
        text: "Night Light"
    }

    WindowDialogSeparator {
        Layout.topMargin: -22
        Layout.leftMargin: 0
        Layout.rightMargin: 0
    }

    Column {
        Layout.topMargin: -16
        Layout.fillWidth: true

        ConfigSwitch {
            width: parent.width
            icon: "check"
            text: "Enable now"
            checked: NightLight.temperatureActive
            onToggled: (value) => NightLight.toggleTemperature(value)
        }

        ConfigSwitch {
            width: parent.width
            icon: "night_sight_auto"
            text: "Automatic"
            checked: ShellSettings.nightLightAutomatic
            onToggled: (value) => ShellSettings.setNightLightAutomatic(value)
        }

        WindowDialogSlider {
            width: parent.width
            text: "Intensity"
            from: 6500
            to: 1200
            stopIndicatorValues: [5000, to]
            value: ShellSettings.nightLightColorTemperature
            tooltipContent: Math.round(value) + "K"
            onMoved: ShellSettings.setNightLightColorTemperature(value)
        }
    }

    WindowDialogSectionHeader {
        text: "Anti-flashbang (experimental)"
    }

    WindowDialogSeparator {
        Layout.topMargin: -22
        Layout.leftMargin: 0
        Layout.rightMargin: 0
    }

    Column {
        Layout.topMargin: -16
        Layout.fillWidth: true

        ConfigSwitch {
            width: parent.width
            icon: "filter"
            text: "Content adjustment"
            tooltip: "Dims screen content as needed (Hyprland screen shader)"
            checked: AntiFlashbang.enabled
            onToggled: (value) => {
                if (value)
                    AntiFlashbang.enable()
                else
                    AntiFlashbang.disable()
            }
        }

        ConfigSwitch {
            width: parent.width
            icon: "light_mode"
            text: "Brightness adjustment"
            tooltip: "Adapts the physical screen brightness after content switches"
            checked: ShellSettings.antiFlashbangBrightness
            onToggled: (value) => ShellSettings.setAntiFlashbangBrightness(value)
        }
    }

    WindowDialogSectionHeader {
        text: "Brightness"
    }

    WindowDialogSeparator {
        Layout.topMargin: -22
        Layout.leftMargin: 0
        Layout.rightMargin: 0
    }

    Column {
        Layout.topMargin: -16
        Layout.fillWidth: true

        WindowDialogSlider {
            width: parent.width
            enabled: root.brightnessAvailable
            value: root.brightnessValue
            tooltipContent: Math.round(value * 100) + "%"
            onMoved: root.brightnessMoved(value)
        }
    }

    WindowDialogSectionHeader {
        text: "Gamma"
    }

    WindowDialogSeparator {
        Layout.topMargin: -22
        Layout.leftMargin: 0
        Layout.rightMargin: 0
    }

    Column {
        Layout.topMargin: -16
        Layout.fillWidth: true

        WindowDialogSlider {
            width: parent.width
            from: Tokens.controlGammaLowerLimit / 100
            to: 1
            value: root.gamma / 100
            tooltipContent: Math.round(value * 100) + "%"
            onMoved: root.gammaMoved(value * 100)
        }
    }

    WindowDialogButtonRow {
        Layout.fillWidth: true

        Item {
            Layout.fillWidth: true
        }

        DialogButton {
            buttonText: "Done"
            onClicked: root.dismiss()
        }
    }
}
