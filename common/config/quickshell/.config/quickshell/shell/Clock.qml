import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Bar clock (BAR-4, D-170 — dots-hyprland ClockWidget): time in 17 px, a bullet
// dot, then the long date in 15 px, all colOnLayer1 with 4 px spacing. The time
// honours the 24-hour shell setting (SETTINGS-5); the date shows weekday and
// day/month (dots dateFormat "ddd, dd/MM").
// Vertical mode (left/right bar, D-195) stacks the time and a compact date
// (dd/MM) in a single column at the smaller size so it fits the 40 px bar.
Item {
    id: clockRoot

    property bool vertical: false

    readonly property string timeText: Qt.formatDateTime(clock.date,
        ShellSettings.clockFormat)
    readonly property string dateText: Qt.formatDateTime(clock.date, "ddd, dd/MM")
    readonly property string shortDateText: Qt.formatDateTime(clock.date, "dd/MM")

    implicitWidth: vertical ? Tokens.barHeight : rowLayout.implicitWidth
    implicitHeight: vertical ? columnLayout.implicitHeight : Tokens.barHeight

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    RowLayout {
        id: rowLayout
        visible: !clockRoot.vertical
        anchors.centerIn: parent
        spacing: Tokens.barClockGap

        Text {
            text: clockRoot.timeText
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barClockTimeSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            text: "•"
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barClockDateSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            text: clockRoot.dateText
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.barClockDateSize)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    ColumnLayout {
        id: columnLayout
        visible: clockRoot.vertical
        anchors.centerIn: parent
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: clockRoot.timeText
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: clockRoot.shortDateText
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }
}
