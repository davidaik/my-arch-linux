import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Dots-hyprland calendar bottom widget (D-172 — dots BottomWidgetGroup with
// CalendarWidget): collapsible layer-1 card. Collapsed shows the date pill row
// ("Tue, December 30") with an expand chevron; expanded shows the month
// header (month pill, previous/next chevrons), the Monday-first weekday row
// and six week rows of 30 px day cells, today filled with the primary colour.
Rectangle {
    id: root

    property bool expanded: false

    readonly property string monthLabel: Qt.formatDate(
        calendarView.focusedDate, "MMMM yyyy")
    readonly property string collapsedDate: Qt.formatDate(new Date(),
        "dddd, MMMM dd")
    readonly property bool showingCurrentMonth: {
        var now = new Date()
        return calendarView.focusedDate.getFullYear() === now.getFullYear()
            && calendarView.focusedDate.getMonth() === now.getMonth()
    }

    implicitHeight: expanded
        ? calendarColumn.implicitHeight + Tokens.controlCalendarPad * 2
        : Tokens.controlCalendarCollapsedHeight
    radius: Tokens.radiusNormal
    color: Theme.c.colLayer1
    clip: true

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.OutCubic
        }
    }

    // Snap the shared CalendarView back to today's month.
    function resetMonth() {
        var now = new Date()
        var diff = (now.getFullYear() - calendarView.focusedDate.getFullYear())
            * 12 + (now.getMonth() - calendarView.focusedDate.getMonth())
        if (diff !== 0)
            calendarView.scrollMonthsAndSnap(diff)
    }

    // --- Collapsed row ------------------------------------------------------
    Item {
        id: collapsedRow
        visible: !root.expanded
        anchors.fill: parent
        anchors.leftMargin: Tokens.controlCalendarPad
        anchors.rightMargin: Tokens.controlCalendarPad

        MouseArea {
            id: expandMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = true
        }

        RowLayout {
            anchors.fill: parent
            spacing: Tokens.controlCalendarCollapsedGap

            Rectangle {
                Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                radius: Tokens.radiusFull
                color: expandMouse.containsMouse ? Theme.c.colLayer2Hover
                    : Theme.c.colLayer2

                Icon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_up"
                    size: Tokens.fontSizeLarger
                    color: Theme.c.colOnLayer1
                }
            }

            Text {
                text: root.collapsedDate
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }

            Item { Layout.fillWidth: true }
        }
    }

    // --- Expanded calendar --------------------------------------------------
    ColumnLayout {
        id: calendarColumn
        visible: root.expanded
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.controlCalendarPad
        spacing: Tokens.controlCalendarGap

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.controlCalendarGap

            Rectangle {
                Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                radius: Tokens.radiusFull
                color: collapseMouse.containsMouse ? Theme.c.colLayer2Hover
                    : Theme.c.colLayer2

                Icon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_down"
                    size: Tokens.fontSizeLarger
                    color: Theme.c.colOnLayer1
                }

                MouseArea {
                    id: collapseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.expanded = false
                }
            }

            Rectangle {
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                Layout.preferredWidth: monthText.implicitWidth
                    + Tokens.gapMedium * 2
                radius: Tokens.radiusFull
                color: monthMouse.containsMouse ? Theme.c.colLayer2Hover
                    : Theme.c.colLayer2

                Text {
                    id: monthText
                    anchors.centerIn: parent
                    text: (root.showingCurrentMonth ? "" : "• ") + root.monthLabel
                    color: Theme.c.colOnLayer1
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }

                MouseArea {
                    id: monthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetMonth()
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                radius: Tokens.radiusFull
                color: prevMouse.containsMouse ? Theme.c.colLayer2Hover
                    : Theme.c.colLayer2

                Icon {
                    anchors.centerIn: parent
                    name: "chevron_left"
                    size: Tokens.fontSizeLarger
                    color: Theme.c.colOnLayer1
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calendarView.scrollMonthsAndSnap(-1)
                }
            }

            Rectangle {
                Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
                Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
                radius: Tokens.radiusFull
                color: nextMouse.containsMouse ? Theme.c.colLayer2Hover
                    : Theme.c.colLayer2

                Icon {
                    anchors.centerIn: parent
                    name: "chevron_right"
                    size: Tokens.fontSizeLarger
                    color: Theme.c.colOnLayer1
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calendarView.scrollMonthsAndSnap(1)
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.controlCalendarGap

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                delegate: Item {
                    required property string modelData
                    Layout.preferredWidth: Tokens.controlCalendarCell
                    Layout.preferredHeight: Tokens.controlCalendarCell

                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData
                        color: Theme.c.colOnLayer1
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // Dots shared CalendarView (D-172, D-175, D-219): six visible week
        // rows of 38 px day cells, wheel scroll and snap-to-month.
        CalendarView {
            id: calendarView
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 7 * Tokens.controlCalendarCell
                + 6 * Tokens.controlCalendarGap
            implicitHeight: 6 * Tokens.controlCalendarCell
                + 5 * Tokens.controlCalendarGap
            locale: Qt.locale()
            buttonSize: Tokens.controlCalendarCell
            buttonSpacing: Tokens.controlCalendarGap
            buttonVerticalSpacing: Tokens.controlCalendarGap

            delegate: Rectangle {
                required property var model
                readonly property bool inMonth: model.month
                    === calendarView.focusedMonth
                implicitWidth: Tokens.controlCalendarCell
                implicitHeight: Tokens.controlCalendarCell
                radius: Tokens.radiusSmall
                color: model.today ? Theme.c.colPrimary : "transparent"

                StyledText {
                    anchors.centerIn: parent
                    text: String(model.day)
                    color: model.today
                        ? Theme.c.colOnPrimary
                        : (inMonth ? Theme.c.colOnLayer1
                            : Theme.c.colOutlineVariant)
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: model.today ? Tokens.weightTitle
                        : Tokens.weightBody
                }
            }
        }
    }
}
