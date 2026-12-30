import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Background clock content (dots ClockWidget, D-201): cookie or digital clock
// plus quote and the "Locked" badge. Used by the desktop BackgroundClock
// widget and by LockSurface (locked: true) so "Show only when locked" and the
// separate locked clock style work on the lock screen.
Column {
    id: root

    property bool locked: false
    property bool forceCenter: false
    // dots ClockWidget lockStatusText: "Locked" badge shown only when enabled
    property bool showLockedText: true
    property string colText: Theme.c.colOnLayer0
    property string lockedTextColor: Theme.c.colOnLayer0
    property real positionX: 0
    property real screenWidth: 0

    readonly property string clockStyle: root.locked
        ? ShellSettings.bgClockStyleLocked : ShellSettings.bgClockStyle
    readonly property bool shouldShow: root.locked
        || !ShellSettings.bgClockShowOnlyWhenLocked
    readonly property int textHorizontalAlignment: {
        if (!ShellSettings.bgDigitalAdaptiveAlignment || root.forceCenter
            || ShellSettings.bgDigitalVertical)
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
        shown: root.clockStyle === "cookie" && root.shouldShow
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
        shown: root.clockStyle === "digital" && root.shouldShow
        fade: false
        sourceComponent: ClockDigital {
            colText: root.colText
            textHorizontalAlignment: root.textHorizontalAlignment
        }
    }

    Row {
        visible: root.locked && root.showLockedText
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Icon {
            name: "lock"
            size: Theme.fs(22)
            color: root.clockStyle === "cookie"
                ? Theme.c.colOnSecondaryContainer : root.colText
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: "Locked"
            color: root.clockStyle === "cookie"
                ? Theme.c.colOnSecondaryContainer : root.colText
            style: Text.Raised
            styleColor: Theme.c.colShadow
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(17)
            font.weight: Font.Normal
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
