import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Digital background clock (dots DigitalClock, D-201): system-font time with
// the Google Sans Flex variable axes (width / roundness), optional vertical
// hour/minute split, date and quote, per the Background → Widget: Clock
// digital options.
ColumnLayout {
    id: root

    property string colText: Theme.c.colOnLayer0
    property int textHorizontalAlignment: Text.AlignHCenter

    spacing: 4

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property string timeText: Qt.formatDateTime(clock.date,
        ShellSettings.clockFormat)
    readonly property string dateText: Qt.formatDateTime(clock.date,
        "dddd, dd/MM")

    BackgroundClockText {
        id: timeTextTop
        Layout.fillWidth: true
        text: ShellSettings.bgDigitalVertical
            ? root.timeText.split(":")[0].padStart(2, "0") : root.timeText
        color: root.colText
        horizontalAlignment: Text.AlignHCenter
        animateChange: ShellSettings.bgDigitalAnimateChange
        font {
            family: ShellSettings.bgDigitalFontFamily
            pixelSize: Theme.fs(ShellSettings.bgDigitalFontSize)
            weight: ShellSettings.bgDigitalFontWeight
            variableAxes: ({
                "wdth": ShellSettings.bgDigitalFontWidth,
                "ROND": ShellSettings.bgDigitalFontRoundness
            })
        }
    }

    Loader {
        Layout.topMargin: -40
        Layout.fillWidth: true
        active: ShellSettings.bgDigitalVertical
        visible: active
        sourceComponent: BackgroundClockText {
            text: {
                var parts = root.timeText.split(":")
                return parts.length > 1
                    ? parts[1].split(" ")[0].padStart(2, "0") : ""
            }
            color: root.colText
            horizontalAlignment: root.textHorizontalAlignment
            animateChange: ShellSettings.bgDigitalAnimateChange
            font {
                family: ShellSettings.bgDigitalFontFamily
                pixelSize: Theme.fs(ShellSettings.bgDigitalFontSize)
                weight: ShellSettings.bgDigitalFontWeight
                variableAxes: ({
                    "wdth": ShellSettings.bgDigitalFontWidth,
                    "ROND": ShellSettings.bgDigitalFontRoundness
                })
            }
        }
    }

    BackgroundClockText {
        visible: ShellSettings.bgDigitalShowDate
        Layout.topMargin: -20
        Layout.fillWidth: true
        text: root.dateText
        color: root.colText
        horizontalAlignment: root.textHorizontalAlignment
        animateChange: false
    }

    BackgroundClockText {
        visible: ShellSettings.bgClockQuoteEnable
            && ShellSettings.bgClockQuoteText.length > 0
        Layout.fillWidth: true
        text: ShellSettings.bgClockQuoteText
        color: root.colText
        horizontalAlignment: root.textHorizontalAlignment
        animateChange: false
        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
    }
}
