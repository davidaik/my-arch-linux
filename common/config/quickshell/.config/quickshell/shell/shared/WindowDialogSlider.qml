import QtQuick
import "Tokens.js" as Tokens

// Labelled dialog slider — dots-hyprland WindowDialogSlider (D-219).
// ContentSubsectionLabel above a Configuration.S StyledSlider with 4 px side
// margins.
Column {
    id: root

    property alias text: sliderName.text
    property alias from: sliderWidget.from
    property alias to: sliderWidget.to
    property alias value: sliderWidget.value
    property alias tooltipContent: sliderWidget.tooltipContent
    property alias stopIndicatorValues: sliderWidget.stopIndicatorValues

    signal moved()

    spacing: -2

    ContentSubsectionLabel {
        id: sliderName
        visible: text && text.length > 0
        text: ""
        anchors {
            left: parent.left
            right: parent.right
        }
    }
    StyledSlider {
        id: sliderWidget
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: 4
            rightMargin: 4
        }
        configuration: StyledSlider.Configuration.S
        onMoved: root.moved()
    }
}
