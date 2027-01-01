import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Background clock content (dots ClockWidget, D-201): cookie or digital clock
// plus quote, for the desktop BackgroundClock widget.
Column {
    id: root

    property string colText: Theme.c.colOnLayer0
    property real positionX: 0
    property real screenWidth: 0

    readonly property string clockStyle: ShellSettings.bgClockStyle
    readonly property int textHorizontalAlignment: {
        if (!ShellSettings.bgDigitalAdaptiveAlignment || ShellSettings.bgDigitalVertical)
            return Text.AlignHCenter
        if (root.positionX < root.screenWidth / 3)
            return Text.AlignLeft
        if (root.positionX > root.screenWidth * 2 / 3)
            return Text.AlignRight
        return Text.AlignHCenter
    }

    spacing: 10

    FadeLoader {
        anchors.horizontalCenter: parent.horizontalCenter
        shown: root.clockStyle === "cookie"
        fade: false
        sourceComponent: Column {
            spacing: 10
            CookieClock {
                anchors.horizontalCenter: parent.horizontalCenter
            }
            FadeLoader {
                anchors.horizontalCenter: parent.horizontalCenter
                shown: ShellSettings.bgClockQuoteEnable
                    && ShellSettings.bgClockQuoteText !== ""
                sourceComponent: CookieQuote {}
            }
        }
    }

    FadeLoader {
        anchors.horizontalCenter: parent.horizontalCenter
        shown: root.clockStyle === "digital"
        fade: false
        sourceComponent: ClockDigital {
            colText: root.colText
            textHorizontalAlignment: root.textHorizontalAlignment
        }
    }
}
