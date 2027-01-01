import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Eye protection dialog (D-227, CC-2, D-335): night light, anti-flashbang,
// brightness and gamma in joined rows. Opened from the Night Light and
// Anti-flashbang toggles of the control center, which owns the brightness and
// gamma values, so the dialog and the quick sliders edit the same state.
WindowDialog {
    id: root

    property real gamma: 100
    property real brightnessValue: 0
    property bool brightnessAvailable: false

    signal gammaMoved(real value)
    signal brightnessMoved(real value)

    icon: "nightlight"
    title: "Eye protection"

    SettingsGroup {
        title: "Night Light"
        rowColor: Theme.c.colSurfaceContainerHighest

        SettingsSwitchRow {
            icon: "check"
            text: "Enable now"
            checked: NightLight.temperatureActive
            onToggled: (value) => NightLight.toggleTemperature(value)
        }
        SettingsSwitchRow {
            icon: "night_sight_auto"
            text: "Automatic"
            checked: ShellSettings.nightLightAutomatic
            onToggled: (value) => ShellSettings.setNightLightAutomatic(value)
        }
        SettingsSliderRow {
            icon: "thermostat"
            text: "Intensity"
            unit: " K"
            from: 6500
            to: 1200
            value: ShellSettings.nightLightColorTemperature
            onMoved: (value) => ShellSettings.setNightLightColorTemperature(value)
        }
    }

    SettingsGroup {
        title: "Anti-flashbang (experimental)"
        rowColor: Theme.c.colSurfaceContainerHighest

        SettingsSwitchRow {
            icon: "filter"
            text: "Content adjustment"
            description: "Dims bright screen content as needed"
            checked: AntiFlashbang.enabled
            onToggled: (value) => {
                if (value)
                    AntiFlashbang.enable()
                else
                    AntiFlashbang.disable()
            }
        }
        SettingsSwitchRow {
            icon: "light_mode"
            text: "Brightness adjustment"
            description: "Changes the screen brightness after content switches"
            checked: ShellSettings.antiFlashbangBrightness
            onToggled: (value) => ShellSettings.setAntiFlashbangBrightness(value)
        }
    }

    SettingsGroup {
        title: "Screen"
        rowColor: Theme.c.colSurfaceContainerHighest

        SettingsSliderRow {
            icon: "brightness_6"
            text: "Brightness"
            unit: "%"
            available: root.brightnessAvailable
            value: root.brightnessValue * 100
            onMoved: (value) => root.brightnessMoved(value / 100)
        }
        SettingsSliderRow {
            icon: "wb_twilight"
            text: "Gamma"
            unit: "%"
            from: Tokens.controlGammaLowerLimit
            value: root.gamma
            onMoved: (value) => root.gammaMoved(value)
        }
    }

    actions: [
        DialogButton {
            variant: "filled"
            buttonText: "Done"
            onClicked: root.dismiss()
        }
    ]
}
