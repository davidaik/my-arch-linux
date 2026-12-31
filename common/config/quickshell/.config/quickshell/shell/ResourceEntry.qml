import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One resource ring + usage number in the bar's resource module (dots
// Resource, D-170): a 20 px RingProgress (2 px line, 16 px filled icon) followed
// by the rounded percentage in 15 px colOnLayer1.
RowLayout {
    id: root

    property string iconName: ""
    property real usage: 0
    property real warnAt: 1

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

    // Dots Resource reserves the width of "100" so percentages do not shift
    // the bar while the value changes.
    Item {
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: fullPercentageTextMetrics.width
        implicitHeight: percentageText.implicitHeight

        TextMetrics {
            id: fullPercentageTextMetrics
            text: "100"
            font.pixelSize: Theme.fs(Tokens.barResourceNumberSize)
        }

        StyledText {
            id: percentageText
            anchors.centerIn: parent
            text: String(Math.round(root.usage * 100))
            color: Theme.c.colOnLayer1
            font.pixelSize: Theme.fs(Tokens.barResourceNumberSize)
        }
    }
}
