import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Calendar of the date and time panel (D-172, D-308, D-311, D-317): today's
// date in large type, the month with a Today button (only while another month is
// shown) and previous/next buttons, the Monday-first weekday row and six week
// rows of 40 px cells, today in a cookie shape and weekends tinted. The
// surrounding card belongs to DateTimeTabs.
Item {
    id: root

    implicitHeight: layout.implicitHeight

    readonly property date today: new Date()
    readonly property bool showingCurrentMonth:
        calendarView.focusedDate.getFullYear() === today.getFullYear()
        && calendarView.focusedDate.getMonth() === today.getMonth()
    // Seven cells spread over the full width.
    readonly property real cellGap: Math.max(0,
        (width - 7 * Tokens.controlCalendarCell) / 6)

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

        Text {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.calendarDateHeight
            Layout.leftMargin: Tokens.gapMedium
            Layout.rightMargin: Tokens.gapMedium
            verticalAlignment: Text.AlignVCenter
            text: Qt.formatDate(root.today, "dddd, d MMMM")
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontTitle
            font.pixelSize: Theme.fs(Tokens.calendarDateSize)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightStrong)
            // The longest dates shrink instead of being cut off.
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Tokens.fontSizeNormal
            textFormat: Text.PlainText
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.controlCalendarGap

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.gapMedium
                text: Qt.formatDate(calendarView.focusedDate, "MMMM yyyy")
                color: Theme.c.colOnLayer1
                elide: Text.ElideRight
                font.family: Tokens.fontTitle
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                textFormat: Text.PlainText
            }

            MorphButton {
                id: todayButton
                visible: !root.showingCurrentMonth
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                Layout.preferredWidth: todayText.implicitWidth
                    + Tokens.gapLarge * 2
                color: Theme.c.colSecondaryContainer
                contentColor: Theme.c.colOnSecondaryContainer
                onClicked: calendarView.scrollToToday()

                Text {
                    id: todayText
                    anchors.centerIn: parent
                    text: "Today"
                    color: todayButton.contentColor
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                    textFormat: Text.PlainText
                }
            }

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
                    color: Theme.c.colOnLayer1Muted
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightBody)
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
                readonly property bool weekend: model.date.getDay() % 6 === 0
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
                        : (!day.inMonth ? Theme.c.colOnLayer1Muted
                            : day.weekend ? Theme.c.colTertiary
                                : Theme.c.colOnLayer2)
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
