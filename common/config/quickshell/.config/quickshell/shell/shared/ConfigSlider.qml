import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSlider (D-189, D-193): 19 px symbol + 120 px label in
// colOnSecondaryContainer followed by a configuration-XS Material 3 slider
// (our Slider matches dots StyledSlider, D-175) with a drag value tooltip and
// an optional row tooltip. Controlled: bind `value`, react to moved(real) and
// released().
RowLayout {
    id: root

    property string icon: ""
    property string text: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property bool usePercentTooltip: true
    property string tooltip: ""

    readonly property bool hovered: rowHover.hovered

    signal moved(real value)
    signal released()

    Layout.fillWidth: true
    // D-199: flush left with section headings; keep the 8 px right inset.
    Layout.rightMargin: Tokens.settingsRowPadding
    spacing: Tokens.gapMedium

    HoverHandler {
        id: rowHover
    }

    RowLayout {
        spacing: Tokens.gapMedium

        Icon {
            visible: root.icon !== ""
            Layout.alignment: Qt.AlignVCenter
            name: root.icon
            size: Tokens.settingsChoiceIconSize
            color: Theme.c.colOnSecondaryContainer
        }
        Text {
            Layout.preferredWidth: Tokens.settingsSliderLabelWidth
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            color: Theme.c.colOnSecondaryContainer
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    Slider {
        id: slider
        Layout.fillWidth: true
        Layout.preferredHeight: Tokens.settingsSliderHeight
        Layout.alignment: Qt.AlignVCenter
        configuration: Tokens.sliderConfigXS
        usePercentTooltip: root.usePercentTooltip
        from: root.from
        to: root.to
        value: root.value
        onMoved: (v) => root.moved(v)
        onReleased: root.released()
    }

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled
    }
}
