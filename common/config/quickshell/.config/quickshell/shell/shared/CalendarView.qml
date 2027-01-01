import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Month calendar scroll view — dots-hyprland CalendarView (D-219).
// Six visible week rows (plus `paddingWeeks` rows above/below for smooth
// scrolling), wheel scrolls by weeks and snaps `targetWeekDiff`; the focused
// date is the last day of the third visible week (the reference's anchor).
// Rows are counted from the week that holds the 1st of today's month, in
// calendar days, so month jumps always start at the week of the 1st (D-317).
Item {
    id: root

    property Component delegate: Text {
        required property var model
        text: model.day
    }

    property int paddingWeeks: 2
    property var locale: Qt.locale()

    function addDays(date, days) {
        return new Date(date.getFullYear(), date.getMonth(),
            date.getDate() + days)
    }
    function weekStart(date) {
        var firstDay = root.locale && root.locale.firstDayOfWeek !== undefined
            ? root.locale.firstDayOfWeek : Locale.Monday
        var jsFirst = (firstDay === Locale.Sunday) ? 0 : 1
        return root.addDays(date, -((date.getDay() - jsFirst + 7) % 7))
    }
    // Last day of the third visible week, `weeks` after the first one.
    function focusedDateAt(weeks) {
        return root.addDays(root.originWeek,
            (weeks + root.focusedWeekIndex) * 7 + root.focusDayOfWeekIndex)
    }

    // Counts from the scroll target, not from the animated position, so quick
    // clicks add up.
    function scrollMonthsAndSnap(x) {
        var focused = root.focusedDateAt(Math.trunc(root.targetWeekDiff))
        var target = root.weekStart(new Date(focused.getFullYear(),
            focused.getMonth() + x, 1))
        // Rounding absorbs the hour of a daylight saving change.
        root.targetWeekDiff = Math.round((target.getTime()
            - root.originWeek.getTime()) / root.millisPerWeek)
    }

    function scrollToToday() {
        root.targetWeekDiff = 0
    }

    property int weeksPerScroll: 1
    property real targetWeekDiff: 0
    property real weekDiff: targetWeekDiff
    property int contentWeekDiff: weekDiff
    property bool scrolling: false

    Behavior on weekDiff {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveStandardDecel
        }
    }
    Timer {
        id: scrollAnimationCheckTimer
        interval: 30
        onTriggered: root.scrolling = false
    }
    onWeekDiffChanged: {
        scrolling = true
        scrollAnimationCheckTimer.restart()
    }

    MouseArea {
        anchors.fill: parent
        onWheel: (wheel) => {
            // Scrolling down advances the calendar.
            root.targetWeekDiff += wheel.angleDelta.y / 120
                * -root.weeksPerScroll
        }
    }

    readonly property int millisPerWeek: 7 * 24 * 60 * 60 * 1000
    readonly property int totalWeeks: 6 + (paddingWeeks * 2)
    readonly property int focusedWeekIndex: 2
    readonly property int focusDayOfWeekIndex: 6

    readonly property date originWeek: {
        var now = new Date()
        return root.weekStart(new Date(now.getFullYear(), now.getMonth(), 1))
    }
    property date dateInFirstWeek: root.addDays(root.originWeek,
        (root.contentWeekDiff - root.paddingWeeks) * 7)
    property date focusedDate: root.focusedDateAt(root.contentWeekDiff)
    property int focusedMonth: focusedDate.getMonth() + 1

    property real verticalPadding: 0
    property real buttonSize: 40
    property real buttonSpacing: 2
    property real buttonVerticalSpacing: buttonSpacing
    implicitHeight: (6 * buttonSize) + (5 * buttonVerticalSpacing)
        + (2 * verticalPadding)
    implicitWidth: weeksColumn.implicitWidth
    clip: true

    ColumnLayout {
        id: weeksColumn
        anchors {
            left: parent.left
            right: parent.right
        }
        y: {
            var spacePerExtraRow = root.buttonSize + root.buttonVerticalSpacing
            var origin = -(spacePerExtraRow * root.paddingWeeks)
            var diff = root.weekDiff * spacePerExtraRow
            return origin + (-diff % spacePerExtraRow) + root.verticalPadding
        }
        spacing: root.buttonVerticalSpacing

        Repeater {
            model: root.totalWeeks

            WeekRow {
                required property int index
                locale: root.locale
                date: root.addDays(root.dateInFirstWeek, index * 7)
                Layout.fillWidth: true
                spacing: root.buttonSpacing
                delegate: root.delegate
            }
        }
    }
}
