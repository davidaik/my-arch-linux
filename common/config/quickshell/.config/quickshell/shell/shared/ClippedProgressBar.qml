import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import "Tokens.js" as Tokens

// Rounded progress bar whose centre text punches through as a mask —
// dots-hyprland ClippedProgressBar (D-219). Used by the bar battery
// indicator.
ProgressBar {
    id: root

    property bool vertical: false
    property real valueBarWidth: 30
    property real valueBarHeight: 18
    property color highlightColor: Theme.c.colOnSecondaryContainer
    property color trackColor: Tokens.withAlpha(highlightColor, 0.5)
    property alias radius: contentItem.radius
    property string text: String(Math.round(value * 100))
    default property Item textMask: Item {
        width: root.valueBarWidth
        height: root.valueBarHeight
        StyledText {
            anchors.centerIn: parent
            font: root.font
            text: root.text
        }
    }

    font {
        pixelSize: Theme.fs(Tokens.fontSizeSmallie)
        weight: text.length > 2 ? Tokens.weightMedium : Font.DemiBold
    }

    background: Item {
        implicitHeight: root.valueBarHeight
        implicitWidth: root.valueBarWidth
    }

    contentItem: Rectangle {
        id: contentItem
        anchors.fill: parent
        radius: Tokens.radiusFull
        color: root.trackColor
        visible: false

        Rectangle {
            id: progressFill
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
                right: undefined
            }
            width: parent.width * root.visualPosition
            height: parent.height

            states: State {
                name: "vertical"
                when: root.vertical
                AnchorChanges {
                    target: progressFill
                    anchors.top: undefined
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                }
                PropertyChanges {
                    target: progressFill
                    width: parent.width
                    height: parent.height * root.visualPosition
                }
            }

            radius: Tokens.radiusUnsharpen
            color: root.highlightColor
        }
    }

    OpacityMask {
        id: roundingMask
        visible: false
        anchors.fill: parent
        source: contentItem
        maskSource: Rectangle {
            width: contentItem.width
            height: contentItem.height
            radius: contentItem.radius
        }
    }

    OpacityMask {
        anchors.fill: parent
        source: roundingMask
        invert: true
        maskSource: root.textMask
    }
}
