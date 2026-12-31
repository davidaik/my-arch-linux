import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSlider (D-189, D-193, D-219): 19 px OptionalMaterialSymbol
// + 120 px label in colOnSecondaryContainer followed by a configuration-XS
// dots StyledSlider with a drag value tooltip and an optional row tooltip.
// Controlled: bind `value` and react to moved(real).
RowLayout {
    id: root

    property string icon: ""
    property string text: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property bool usePercentTooltip: true
    property string tooltip: ""
    // Compatibility alias for the old Slider.released() signal.
    signal released()
    signal moved(real value)

    readonly property bool hovered: rowHover.hovered

    Layout.fillWidth: true
    // D-199: flush left with section headings; keep the 8 px right inset.
    Layout.rightMargin: Tokens.settingsRowPadding
    spacing: Tokens.gapMedium

    HoverHandler {
        id: rowHover
    }

    RowLayout {
        spacing: Tokens.gapMedium

        OptionalMaterialSymbol {
            icon: root.icon
            iconSize: Tokens.settingsChoiceIconSize
        }
        StyledText {
            Layout.preferredWidth: Tokens.settingsSliderLabelWidth
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            elide: Text.ElideRight
            color: Theme.c.colOnSecondaryContainer
        }
    }

    StyledSlider {
        id: slider
        Layout.fillWidth: true
        Layout.preferredHeight: Tokens.settingsSliderHeight
        Layout.alignment: Qt.AlignVCenter
        configuration: StyledSlider.Configuration.XS
        usePercentTooltip: root.usePercentTooltip
        from: root.from
        to: root.to
        value: root.value
        onMoved: root.moved(value)
        // Preserve the old controlled Slider.released() signal for callers
        // that commit on release.
        onPressedChanged: if (!pressed) root.released()
    }

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled
    }
}
