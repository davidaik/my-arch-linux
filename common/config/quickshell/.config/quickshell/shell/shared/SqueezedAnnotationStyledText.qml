import QtQuick
import "Tokens.js" as Tokens

// Fitted annotation label — dots-hyprland SqueezedAnnotationStyledText
// (D-219). Finds the largest font size (binary search) that fits the box,
// rotating 90° when the text and area aspect ratios disagree.
Item {
    id: root

    property real scaleFactor: 1.0
    property alias font: textWidget.font
    property alias color: textWidget.color
    property string text: ""
    property bool rotate90: false
    property real maxFontPixelSize: 100
    property bool searching: false
    property real searchPixelSize: Tokens.fontSizeSmall
    property real renderPixelSize: Tokens.fontSizeSmall

    visible: false
    font.pixelSize: Theme.fs(searching ? searchPixelSize : renderPixelSize
        * scaleFactor)

    Component.onCompleted: updateText()
    onTextChanged: updateText()
    onWidthChanged: updateText()
    onHeightChanged: updateText()

    function updateText() {
        root.rotate90 = false
        if (root.width <= 0 || root.height <= 0)
            return
        var textAspectRatio = textMetrics.width / Math.max(1, textMetrics.height)
        var areaAspectRatio = root.width / root.height
        if ((textAspectRatio > 1 && areaAspectRatio < 1)
            || (textAspectRatio < 1 && areaAspectRatio > 1))
            root.rotate90 = true
        var targetHeight = (root.rotate90 ? root.width : root.height)
            / root.scaleFactor

        var lower = 0
        var upper = root.maxFontPixelSize
        root.searching = true
        while (upper - lower > 0.00001) {
            var mid = (lower + upper) / 2
            root.searchPixelSize = mid
            if (textWidget.contentHeight > targetHeight)
                upper = mid
            else
                lower = mid
        }
        root.renderPixelSize = lower
        root.searching = false
        root.visible = true
    }

    TextMetrics {
        id: textMetrics
        text: root.text
        font: root.font
    }

    StyledText {
        id: textWidget
        anchors.centerIn: parent
        width: root.rotate90 ? parent.height : parent.width
        text: root.text
        rotation: root.rotate90 ? 90 : 0
        renderType: Text.QtRendering
        wrapMode: Text.Wrap
        color: root.color
    }
}
