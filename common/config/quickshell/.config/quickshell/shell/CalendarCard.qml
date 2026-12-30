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
    property int monthShift: 0

    readonly property var viewDate: {
        const d = new Date()
        return new Date(d.getFullYear(), d.getMonth() + monthShift, 1)
    }
    readonly property string monthLabel: Qt.formatDate(viewDate, "MMMM yyyy")
    readonly property string collapsedDate: Qt.formatDate(new Date(),
        "ddd, MMMM dd")
    readonly property var cells: buildCells()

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

    function buildCells() {
        const today = new Date()
        const year = root.viewDate.getFullYear()
        const month = root.viewDate.getMonth()
        const firstWeekday = (new Date(year, month, 1).getDay() + 6) % 7
        const daysInMonth = new Date(year, month + 1, 0).getDate()
        const daysInPrev = new Date(year, month, 0).getDate()
        const isCurrentMonth = root.monthShift === 0
        const result = []
        for (let i = 0; i < 42; i++) {
            let day
            let inMonth
            if (i < firstWeekday) {
                day = daysInPrev - firstWeekday + 1 + i
                inMonth = false
            } else if (i < firstWeekday + daysInMonth) {
                day = i - firstWeekday + 1
                inMonth = true
            } else {
                day = i - firstWeekday - daysInMonth + 1
                inMonth = false
            }
            result.push({
                day: day,
                inMonth: inMonth,
                today: isCurrentMonth && inMonth && day === today.getDate()
            })
        }
        return result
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
            spacing: Tokens.gapMedium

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

            Text {
                text: "Calendar"
                color: Theme.c.colSubtext
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.weight: Tokens.weightBody
                textFormat: Text.PlainText
            }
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
                    text: root.monthLabel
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
                    onClicked: root.monthShift = 0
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
                    onClicked: root.monthShift = root.monthShift - 1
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
                    onClicked: root.monthShift = root.monthShift + 1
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

        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: 7
            columnSpacing: Tokens.controlCalendarGap
            rowSpacing: Tokens.controlCalendarGap

            Repeater {
                model: root.cells

                delegate: Rectangle {
                    required property var modelData
                    Layout.preferredWidth: Tokens.controlCalendarCell
                    Layout.preferredHeight: Tokens.controlCalendarCell
                    radius: Tokens.radiusSmall
                    color: modelData.today ? Theme.c.colPrimary : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: String(parent.modelData.day)
                        color: parent.modelData.today
                            ? Theme.c.colOnPrimary
                            : (parent.modelData.inMonth
                                ? Theme.c.colOnLayer1
                                : Theme.c.colOutlineVariant)
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: parent.modelData.today
                            ? Tokens.weightTitle : Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
