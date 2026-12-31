import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// One calendar week row — dots-hyprland WeekRow (D-219). Exposes a `model`
// list of { date, day, month, year, today } objects and a delegate.
RowLayout {
    id: root

    required property date date
    property var locale

    property list<var> model: {
        var firstDay = root.locale && root.locale.firstDayOfWeek !== undefined
            ? root.locale.firstDayOfWeek : Locale.Monday
        var jsFirst = (firstDay === Locale.Sunday) ? 0 : 1
        var base = new Date(root.date.getFullYear(), root.date.getMonth(),
            root.date.getDate())
        var day = base.getDay()
        var diff = (day - jsFirst + 7) % 7
        var weekStart = new Date(base.getFullYear(), base.getMonth(),
            base.getDate() - diff)
        var out = []
        var now = new Date()
        for (var i = 0; i < 7; i++) {
            var d = new Date(weekStart.getFullYear(), weekStart.getMonth(),
                weekStart.getDate() + i)
            out.push({
                date: d,
                day: d.getDate(),
                month: d.getMonth() + 1,
                year: d.getFullYear(),
                today: d.getFullYear() === now.getFullYear()
                    && d.getMonth() === now.getMonth()
                    && d.getDate() === now.getDate()
            })
        }
        return out
    }
    property Component delegate: Text {
        required property var model
        text: model.day
    }

    Repeater {
        model: root.model
        delegate: root.delegate
    }
}
