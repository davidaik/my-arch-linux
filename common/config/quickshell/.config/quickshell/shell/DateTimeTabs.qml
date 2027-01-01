import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Calendar, To Do and Timer tabs of the date and time panel — dots-hyprland
// `BottomWidgetGroup` (D-227), moved here from the control center (D-311): a
// layer-1 card with a navigation rail and the selected widget. The tab persists
// in ~/.config/quickshell-state/sidebar.json. Ctrl+Page Up/Down switches tabs.
Rectangle {
    id: root

    readonly property var tabs: [
        { "name": "Calendar", "icon": "calendar_month" },
        { "name": "To Do", "icon": "done_outline" },
        { "name": "Timer", "icon": "schedule" }
    ]
    readonly property int selectedTab: ShellState.dateTimeTab

    implicitWidth: Tokens.dateTimeTabsWidth
    implicitHeight: Tokens.dateTimeCardHeight
    radius: Tokens.controlCardRadius
    color: Theme.c.colLayer1
    clip: true

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier
            && (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)) {
            ShellState.setDateTimeTab(root.selectedTab
                + (event.key === Qt.Key_PageDown ? 1 : -1))
            event.accepted = true
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.controlCalendarPad
        spacing: Tokens.dateTimeRailGap

        NavigationRailTabArray {
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 0
            currentIndex: root.selectedTab
            expanded: false

            NavigationRailButton {
                baseSize: Tokens.controlRailButtonSize
                baseHighlightHeight: Tokens.controlRailHighlightHeight
                showToggledHighlight: false
                toggled: root.selectedTab === 0
                buttonText: root.tabs[0].name
                buttonIcon: root.tabs[0].icon
                onPressed: ShellState.setDateTimeTab(0)
            }
            NavigationRailButton {
                baseSize: Tokens.controlRailButtonSize
                baseHighlightHeight: Tokens.controlRailHighlightHeight
                showToggledHighlight: false
                toggled: root.selectedTab === 1
                buttonText: root.tabs[1].name
                buttonIcon: root.tabs[1].icon
                onPressed: ShellState.setDateTimeTab(1)
            }
            NavigationRailButton {
                baseSize: Tokens.controlRailButtonSize
                baseHighlightHeight: Tokens.controlRailHighlightHeight
                showToggledHighlight: false
                toggled: root.selectedTab === 2
                buttonText: root.tabs[2].name
                buttonIcon: root.tabs[2].icon
                onPressed: ShellState.setDateTimeTab(2)
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            sourceComponent: root.selectedTab === 1 ? todoComponent
                : root.selectedTab === 2 ? timerComponent : calendarComponent
        }
    }

    Component {
        id: calendarComponent
        CalendarCard {
            anchors.fill: parent
            anchors.topMargin: Tokens.controlCalendarPad
            anchors.rightMargin: Tokens.controlCalendarPad
        }
    }
    Component {
        id: todoComponent
        TodoWidget {
            focus: true
            anchors.fill: parent
            anchors.rightMargin: Tokens.gapMedium
            anchors.bottomMargin: Tokens.gapMedium
        }
    }
    Component {
        id: timerComponent
        TimerWidget {
            focus: true
            anchors.fill: parent
            anchors.rightMargin: Tokens.gapMedium
            anchors.bottomMargin: Tokens.gapMedium
        }
    }
}
