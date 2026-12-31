import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Bottom widget group — dots-hyprland `BottomWidgetGroup` (D-227, CC-2).
// Collapsible layer-1 card with Calendar, To Do and Timer tabs: collapsed it
// shows the date and the remaining task count with an expand button; expanded
// it shows a navigation rail with the three tabs, a collapse button and the
// selected widget. Tab and collapsed state persist in
// ~/.config/quickshell-state/sidebar.json (dots Persistent.states.sidebar.
// bottomGroup).
Rectangle {
    id: root

    property var tabs: [
        { "type": "calendar", "name": "Calendar", "icon": "calendar_month" },
        { "type": "todo", "name": "To Do", "icon": "done_outline" },
        { "type": "timer", "name": "Timer", "icon": "schedule" }
    ]

    readonly property int selectedTab: ShellState.sidebarBottomTab
    readonly property bool collapsed: ShellState.sidebarBottomCollapsed
    readonly property int remainingTasks: {
        const list = Todo.list || []
        let count = 0
        for (let i = 0; i < list.length; i++) {
            if (!list[i].done)
                count++
        }
        return count
    }

    implicitHeight: collapsed
        ? collapsedRow.implicitHeight
        : Tokens.controlBottomGroupExpandedHeight
    radius: Tokens.radiusNormal
    color: Theme.c.colLayer1
    clip: true

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.OutCubic
        }
    }

    function collapsedDateText() {
        return Qt.formatDate(new Date(), "ddd, MMM d")
    }

    Keys.onPressed: (event) => {
        if (!root.collapsed && event.modifiers === Qt.ControlModifier
            && (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)) {
            if (event.key === Qt.Key_PageDown)
                ShellState.setSidebarBottomTab(
                    Math.min(root.selectedTab + 1, root.tabs.length - 1))
            else
                ShellState.setSidebarBottomTab(Math.max(root.selectedTab - 1, 0))
            event.accepted = true
        }
    }

    // --- Collapsed row (dots collapsedBottomWidgetGroupRow) ------------------
    RowLayout {
        id: collapsedRow
        visible: opacity > 0
        opacity: root.collapsed ? 1 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.controlCalendarCollapsedGap

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            Layout.margins: Tokens.controlCalendarPad
            Layout.rightMargin: 0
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
            MouseArea {
                id: expandMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.setSidebarBottomCollapsed(false)
            }
        }

        Text {
            Layout.margins: Tokens.controlCalendarPad
            Layout.leftMargin: 0
            text: root.collapsedDateText() + "   •   " + root.remainingTasks
                + (root.remainingTasks === 1 ? " task" : " tasks")
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Item { Layout.fillWidth: true }
    }

    // --- Expanded group (dots bottomWidgetGroupRow) --------------------------
    RowLayout {
        id: expandedRow
        anchors.fill: parent
        visible: opacity > 0
        opacity: root.collapsed ? 0 : 1
        spacing: Tokens.gapHuge

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.OutCubic
            }
        }

        // Navigation rail + collapse button
        Item {
            Layout.fillHeight: true
            Layout.preferredWidth: tabBar.implicitWidth
            Layout.leftMargin: Tokens.gapMedium
            Layout.topMargin: Tokens.gapMedium
            Layout.bottomMargin: Tokens.gapMedium

            NavigationRailTabArray {
                id: tabBar
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Tokens.gapSmall
                currentIndex: root.selectedTab
                expanded: false

                NavigationRailButton {
                    showToggledHighlight: false
                    toggled: root.selectedTab === 0
                    buttonText: root.tabs[0].name
                    buttonIcon: root.tabs[0].icon
                    onPressed: ShellState.setSidebarBottomTab(0)
                }
                NavigationRailButton {
                    showToggledHighlight: false
                    toggled: root.selectedTab === 1
                    buttonText: root.tabs[1].name
                    buttonIcon: root.tabs[1].icon
                    onPressed: ShellState.setSidebarBottomTab(1)
                }
                NavigationRailButton {
                    showToggledHighlight: false
                    toggled: root.selectedTab === 2
                    buttonText: root.tabs[2].name
                    buttonIcon: root.tabs[2].icon
                    onPressed: ShellState.setSidebarBottomTab(2)
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                width: Tokens.controlCalendarHeaderHeight
                height: width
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
                    onClicked: ShellState.setSidebarBottomCollapsed(true)
                }
            }
        }

        // Content area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                id: tabLoader
                anchors.fill: parent
                anchors.bottomMargin: -anchors.topMargin
                sourceComponent: root.selectedTab === 1 ? todoComponent
                    : root.selectedTab === 2 ? timerComponent : calendarComponent
            }
        }
    }

    Component {
        id: calendarComponent
        CalendarCard {
            anchors.fill: parent
            expanded: true
        }
    }
    Component {
        id: todoComponent
        TodoWidget {
            anchors.fill: parent
            anchors.rightMargin: Tokens.gapMedium
            anchors.bottomMargin: Tokens.gapMedium
        }
    }
    Component {
        id: timerComponent
        TimerWidget {
            anchors.fill: parent
            anchors.rightMargin: Tokens.gapMedium
            anchors.bottomMargin: Tokens.gapMedium
        }
    }
}
