import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Calendar of the date and time panel (D-172, D-308, D-311): month
// title (click returns to today's month) with previous/next buttons, the
// Monday-first weekday row and six week rows of 40 px cells, today in a cookie
// shape. The surrounding card belongs to DateTimePanel.
Item {
    id: root

    implicitHeight: layout.implicitHeight

    readonly property bool showingCurrentMonth: {
        var now = new Date()
        return calendarView.focusedDate.getFullYear() === now.getFullYear()
            && calendarView.focusedDate.getMonth() === now.getMonth()
    }
    // Seven cells spread over the full width.
    readonly property real cellGap: Math.max(0,
        (width - 7 * Tokens.controlCalendarCell) / 6)

    // Snap the shared CalendarView back to today's month.
    function resetMonth() {
        var now = new Date()
        var diff = (now.getFullYear() - calendarView.focusedDate.getFullYear())
            * 12 + (now.getMonth() - calendarView.focusedDate.getMonth())
        if (diff !== 0)
            calendarView.scrollMonthsAndSnap(diff)
    }

    component HeaderButton: MorphButton {
        id: headerButton
        property string icon: ""
        Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
        Layout.preferredHeight: Tokens.controlCalendarHeaderHeight

        Icon {
            anchors.centerIn: parent
            name: headerButton.icon
            size: Tokens.iconSize
            color: Theme.c.colOnLayer3
        }
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Tokens.controlCalendarGap

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.controlCalendarGap

            MorphButton {
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                Layout.preferredWidth: monthText.implicitWidth
                    + Tokens.gapMedium * 2
                color: "transparent"
                interactive: !root.showingCurrentMonth
                onClicked: root.resetMonth()

                Text {
                    id: monthText
                    anchors.centerIn: parent
                    text: (root.showingCurrentMonth ? "" : "• ")
                        + Qt.formatDate(calendarView.focusedDate, "MMMM yyyy")
                    color: Theme.c.colOnLayer3
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightStrong)
                    textFormat: Text.PlainText
                }
            }

            Item { Layout.fillWidth: true }

            HeaderButton {
                icon: "chevron_left"
                onClicked: calendarView.scrollMonthsAndSnap(-1)
            }
            HeaderButton {
                icon: "chevron_right"
                onClicked: calendarView.scrollMonthsAndSnap(1)
            }
        }

        Row {
            spacing: root.cellGap

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                delegate: Text {
                    required property string modelData
                    width: Tokens.controlCalendarCell
                    height: Tokens.controlCalendarWeekdayHeight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                    textFormat: Text.PlainText
                }
            }
        }

        // Shared CalendarView (D-219): six visible week rows, wheel scroll and
        // snap-to-month.
        CalendarView {
            id: calendarView
            Layout.fillWidth: true
            // Monday first like the weekday row, whatever the system locale.
            locale: ({ firstDayOfWeek: Locale.Monday })
            buttonSize: Tokens.controlCalendarCell
            buttonSpacing: root.cellGap
            buttonVerticalSpacing: Tokens.controlCalendarGap

            delegate: Item {
                id: day
                required property var model
                readonly property bool inMonth: model.month
                    === calendarView.focusedMonth
                implicitWidth: Tokens.controlCalendarCell
                implicitHeight: Tokens.controlCalendarCell

                Loader {
                    anchors.fill: parent
                    active: day.model.today
                    sourceComponent: MaterialShape {
                        implicitSize: Tokens.controlCalendarCell
                        shape: MaterialShape.Shape.Cookie12Sided
                        color: Theme.c.colPrimary
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: String(day.model.day)
                    color: day.model.today ? Theme.c.colOnPrimary
                        : (day.inMonth ? Theme.c.colOnLayer2
                            : Theme.c.colOnLayer1Muted)
                    font.family: Tokens.fontNumbers
                    font.pixelSize: Theme.fs(Tokens.controlToggleNameSize)
                    font.variableAxes: Tokens.roundedAxes(day.model.today
                        ? Tokens.weightStrong : Tokens.weightBody)
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
