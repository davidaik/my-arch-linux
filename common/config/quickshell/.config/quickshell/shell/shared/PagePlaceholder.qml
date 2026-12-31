import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Empty page placeholder — dots-hyprland PagePlaceholder (D-219).
// Shaped symbol badge with a title and description, fading/sliding in when
// `shown`.
Item {
    id: root

    property bool shown: true
    property alias icon: shapeWidget.text
    property alias title: widgetNameText.text
    property alias description: widgetDescriptionText.text
    property alias shape: shapeWidget.shape
    property alias descriptionHorizontalAlignment:
        widgetDescriptionText.horizontalAlignment

    opacity: shown ? 1 : 0
    visible: opacity > 0
    anchors {
        fill: parent
        topMargin: -30 * (1 - opacity)
        bottomMargin: 30 * (1 - opacity)
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        MaterialShapeWrappedMaterialSymbol {
            id: shapeWidget
            Layout.alignment: Qt.AlignHCenter
            padding: 12
            iconSize: 56
            rotation: -30 * (1 - root.opacity)
        }
        StyledText {
            id: widgetNameText
            visible: title !== ""
            Layout.alignment: Qt.AlignHCenter
            font.family: Tokens.fontTitle
            font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
            font.weight: Tokens.weightTitle
            color: Theme.c.m3outline
            horizontalAlignment: Text.AlignHCenter
        }
        StyledText {
            id: widgetDescriptionText
            visible: description !== ""
            Layout.fillWidth: true
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            color: Theme.c.m3outline
            horizontalAlignment: Text.AlignLeft
            wrapMode: Text.Wrap
        }
    }
}
