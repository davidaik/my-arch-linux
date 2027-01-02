import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One resource ring + usage number in the bar's resource module (dots
// Resource, D-170): a 20 px RingProgress (2 px line, 16 px filled icon) followed
// by the rounded percentage in 15 px colOnLayer1, next to the ring (D-349).
RowLayout {
    id: root

    property string iconName: ""
    property real usage: 0
    property real warnAt: 1
    // The number takes at least the width of this text, so that the bar does
    // not shift when the number of digits changes (D-349).
    property string reservedText: ""

    readonly property bool warning: usage >= warnAt

    spacing: Tokens.barResourceGap
    Layout.alignment: Qt.AlignVCenter

    // Dots ClippedFilledCircularProgress (D-170, D-219): filled ring with the
    // icon punched through as the text mask.
    ClippedFilledCircularProgress {
        implicitSize: Tokens.barResourceSize
        lineWidth: Tokens.barResourceLineWidth
        value: root.usage
        colPrimary: root.warning
            ? Theme.c.colError : Theme.c.colOnSecondaryContainer
        accountForLightBleeding: !root.warning
        enableAnimation: false

        Icon {
            anchors.centerIn: parent
            name: root.iconName
            size: Tokens.barResourceIconSize
            fill: 1
            color: Theme.c.m3onSecondaryContainer
        }
    }

    Item {
        Layout.alignment: Qt.AlignVCenter
        clip: true
        implicitWidth: Math.ceil(Math.max(percentageText.implicitWidth,
            reservedTextMetrics.advanceWidth))
        implicitHeight: percentageText.implicitHeight

        // A third digit slides in (D-350).
        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }

        TextMetrics {
            id: reservedTextMetrics
            text: root.reservedText
            font: percentageText.font
        }

        StyledText {
            id: percentageText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: String(Math.round(root.usage * 100))
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.barResourceNumberSize)
            font.variableAxes: Tokens.barResourceNumberAxes
            font.features: Tokens.barResourceNumberFeatures
        }
    }
}
