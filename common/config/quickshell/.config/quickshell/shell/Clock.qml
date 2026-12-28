import QtQuick
import QtQuick.Layouts
import Quickshell
import "../shared"
import "../shared/Tokens.js" as Tokens

// Bar clock (BAR-3): 24-hour time and date (weekday, day month).
RowLayout {
    id: clockRoot

    spacing: Tokens.gapSmall

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.c.colOnLayer0
        font.family: Tokens.fontNumbers
        font.pixelSize: Tokens.fontSizeNormal
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    Text {
        text: Qt.formatDateTime(clock.date, "ddd, d MMM")
        color: Theme.c.colSubtext
        font.family: Tokens.fontMain
        font.pixelSize: Tokens.fontSizeSmallie
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }
}
