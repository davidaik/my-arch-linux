import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Setting on a continuous range (D-316). Controlled: bind `value`, react to
// moved(real).
SettingsRow {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property string unit: ""

    signal moved(real value)

    StyledText {
        text: Math.round(root.value) + root.unit
        color: Theme.c.colOnSurface
        font.family: Tokens.fontNumbers
        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
        font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
    }

    below: StyledSlider {
        Layout.fillWidth: true
        Layout.preferredHeight: Tokens.settingsControlHeight
        configuration: StyledSlider.Configuration.M
        trackWidth: Tokens.settingsTrackWidth
        trackRadius: 12
        handleHeight: Tokens.settingsControlHeight
        usePercentTooltip: false
        from: root.from
        to: root.to
        stepSize: root.stepSize
        snapMode: Basic.Slider.SnapAlways
        value: root.value
        onMoved: root.moved(value)
    }
}
