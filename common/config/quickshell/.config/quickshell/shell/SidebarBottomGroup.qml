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
    // Temporarily collapsed by the caller without changing the saved state.
    property bool folded: false
    readonly property bool collapsed: folded || ShellState.sidebarBottomCollapsed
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
        ? Tokens.controlCalendarCollapsedHeight
        : Tokens.controlBottomGroupExpandedHeight
    radius: Tokens.controlCardRadius
    color: Theme.c.colLayer1
    clip: true

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationResize)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }

    component ChevronButton: MorphButton {
        id: chevronButton
        property string icon: ""
        width: Tokens.controlCalendarHeaderHeight
        height: width
        Icon {
            anchors.centerIn: parent
            name: chevronButton.icon
            size: Tokens.iconSize
            color: Theme.c.colOnLayer3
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

        ChevronButton {
            Layout.leftMargin: Tokens.controlPanelGap
            Layout.preferredWidth: Tokens.controlCalendarHeaderHeight
            Layout.preferredHeight: Tokens.controlCalendarHeaderHeight
            enabled: !root.folded
            opacity: enabled ? 1 : 0.45
            icon: "keyboard_arrow_up"
            onClicked: ShellState.setSidebarBottomCollapsed(false)
        }

        Text {
            text: root.collapsedDateText()
            color: Theme.c.colOnLayer2
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
            textFormat: Text.PlainText
        }
        Text {
            text: root.remainingTasks
                + (root.remainingTasks === 1 ? " task" : " tasks")
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.controlToggleNameSize)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightBody)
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
        spacing: Tokens.controlCalendarCollapsedGap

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
                currentIndex: root.selectedTab
                expanded: false

                NavigationRailButton {
                    baseSize: Tokens.controlRailButtonSize
                    baseHighlightHeight: Tokens.controlRailHighlightHeight
                    showToggledHighlight: false
                    toggled: root.selectedTab === 0
                    buttonText: root.tabs[0].name
                    buttonIcon: root.tabs[0].icon
                    onPressed: ShellState.setSidebarBottomTab(0)
                }
                NavigationRailButton {
                    baseSize: Tokens.controlRailButtonSize
                    baseHighlightHeight: Tokens.controlRailHighlightHeight
                    showToggledHighlight: false
                    toggled: root.selectedTab === 1
                    buttonText: root.tabs[1].name
                    buttonIcon: root.tabs[1].icon
                    onPressed: ShellState.setSidebarBottomTab(1)
                }
                NavigationRailButton {
                    baseSize: Tokens.controlRailButtonSize
                    baseHighlightHeight: Tokens.controlRailHighlightHeight
                    showToggledHighlight: false
                    toggled: root.selectedTab === 2
                    buttonText: root.tabs[2].name
                    buttonIcon: root.tabs[2].icon
                    onPressed: ShellState.setSidebarBottomTab(2)
                }
            }

            ChevronButton {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                icon: "keyboard_arrow_down"
                onClicked: ShellState.setSidebarBottomCollapsed(true)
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
            anchors.topMargin: Tokens.controlCalendarPad
            anchors.rightMargin: Tokens.controlCalendarPad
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
