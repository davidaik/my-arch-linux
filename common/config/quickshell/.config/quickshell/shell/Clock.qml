import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Bar clock (BAR-4, D-170 — dots-hyprland ClockWidget): time in 17 px, a bullet
// dot, then the long date in 15 px, all colOnLayer1 with 4 px spacing. The time
// honours the 24-hour shell setting (SETTINGS-5); the date shows weekday and
// day/month (dots dateFormat "ddd, dd/MM").
Item {
    id: clockRoot

    readonly property string timeText: Qt.formatDateTime(clock.date,
        ShellSettings.clock24 ? "HH:mm" : "h:mm AP")
    readonly property string dateText: Qt.formatDateTime(clock.date, "ddd, dd/MM")

    implicitWidth: rowLayout.implicitWidth
    implicitHeight: Tokens.barHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: rowLayout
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
}
