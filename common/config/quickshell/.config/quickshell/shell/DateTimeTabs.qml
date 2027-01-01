import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Calendar, To Do and Timer tabs of the date and time panel (D-227, D-311): a
// layer-1 card with connected tab buttons above the selected widget (D-317).
// The tab persists in ~/.config/quickshell-state/sidebar.json. Ctrl+Page
// Up/Down switches tabs.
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

    // Connected like the power profiles; the selected tab is a full pill.
    component PanelTabButton: MorphButton {
        id: tabButton
        required property int index
        required property var modelData
        readonly property bool selected: root.selectedTab === index
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Tokens.dateTimeTabHeight
        leftRadius: selected || index === 0
            ? height / 2 : Tokens.controlRadiusInner
        rightRadius: selected || index === root.tabs.length - 1
            ? height / 2 : Tokens.controlRadiusInner
        color: selected ? Theme.c.colSecondaryContainer : Theme.c.colLayer3Base
        contentColor: selected ? Theme.c.colOnSecondaryContainer
            : Theme.c.colOnLayer3
        onClicked: ShellState.setDateTimeTab(index)

        Row {
            anchors.centerIn: parent
            spacing: Tokens.controlRadiusInner

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: tabButton.modelData.icon
                size: Tokens.fontSizeLarger
                fill: tabButton.selected ? 1 : 0
                color: tabButton.contentColor
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tabButton.modelData.name
                color: tabButton.contentColor
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                textFormat: Text.PlainText
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.controlCalendarPad
        spacing: Tokens.controlCalendarPad

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.controlConnectedGap

            Repeater {
                model: root.tabs
                delegate: PanelTabButton {}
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
        }
    }
    Component {
        id: todoComponent
        TodoWidget {
            focus: true
            anchors.fill: parent
        }
    }
    Component {
        id: timerComponent
        TimerWidget {
            focus: true
            anchors.fill: parent
        }
    }
}
