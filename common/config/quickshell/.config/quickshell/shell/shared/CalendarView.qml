import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Month calendar scroll view — dots-hyprland CalendarView (D-219).
// Six visible week rows (plus `paddingWeeks` rows above/below for smooth
// scrolling), wheel scrolls by weeks and snaps `targetWeekDiff`; the focused
// date is the last day of the third visible week (the reference's anchor).
Item {
    id: root

    property Component delegate: Text {
        required property var model
        text: model.day
    }

    property int paddingWeeks: 2
    property var locale: Qt.locale()

    function scrollMonthsAndSnap(x) {
        var focused = root.focusedDate
        var targetDate = new Date(focused.getFullYear(),
            focused.getMonth() + x, 1)
        var currentFirstShownDate = new Date(root.dateInFirstWeek.getTime()
            + root.paddingWeeks * root.millisPerWeek)
        var diffMillis = targetDate.getTime()
            - currentFirstShownDate.getTime()
        root.targetWeekDiff += Math.round(diffMillis / root.millisPerWeek)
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

    property date dateInFirstWeek: {
        var currentDate = new Date()
        var firstDayThisMonth = new Date(currentDate.getFullYear(),
            currentDate.getMonth(), 1)
        return new Date(firstDayThisMonth.getTime()
            - (root.paddingWeeks * root.millisPerWeek)
            + root.contentWeekDiff * root.millisPerWeek)
    }
    property date focusedDate: {
        var addedTime = (root.paddingWeeks + root.focusedWeekIndex)
            * root.millisPerWeek
        var d = new Date(root.dateInFirstWeek.getTime() + addedTime)
        // Focus the last day of that week (locale aware).
        var firstDay = root.locale && root.locale.firstDayOfWeek !== undefined
            ? root.locale.firstDayOfWeek : Locale.Monday
        var jsFirst = (firstDay === Locale.Sunday) ? 0 : 1
        var diff = (root.focusDayOfWeekIndex - (jsFirst + 6) + 7) % 7
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + diff)
    }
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
                date: new Date(root.dateInFirstWeek.getTime()
                    + index * root.millisPerWeek)
                Layout.fillWidth: true
                spacing: root.buttonSpacing
                delegate: root.delegate
            }
        }
    }
}
