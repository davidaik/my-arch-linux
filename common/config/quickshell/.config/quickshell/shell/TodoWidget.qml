import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// To-do bottom widget — dots-hyprland `TodoWidget` (D-227, CC-2).
// Unfinished / Done tab bar, the two task lists, a + FAB and an inline add
// dialog (click the FAB or press N; Enter adds, Esc closes). Backing state is
// `Todo` (~/.config/quickshell-state/todo.json).
Item {
    id: root

    property bool showAddDialog: false
    readonly property int fabSize: 48
    readonly property int fabMargins: 14

    Keys.onPressed: (event) => {
        if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)
            && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageDown)
                tabBar.incrementCurrentIndex()
            else
                tabBar.decrementCurrentIndex()
            event.accepted = true
        } else if (event.key === Qt.Key_N) {
            root.showAddDialog = true
            event.accepted = true
        } else if (event.key === Qt.Key_Escape && root.showAddDialog) {
            root.showAddDialog = false
            event.accepted = true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        SecondaryTabBar {
            id: tabBar
            currentIndex: swipeView.currentIndex

            SecondaryTabButton {
                buttonText: "Unfinished"
                buttonIcon: "checklist"
                onClicked: swipeView.currentIndex = 0
            }
            SecondaryTabButton {
                buttonText: "Done"
                buttonIcon: "check_circle"
                onClicked: swipeView.currentIndex = 1
            }
        }

        SwipeView {
            id: swipeView
            Layout.topMargin: Tokens.gapMedium
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.gapMedium
            clip: true
            currentIndex: tabBar.currentIndex

            TodoTaskList {
                listBottomPadding: root.fabSize + root.fabMargins * 2
                emptyPlaceholderIcon: "check_circle"
                emptyPlaceholderText: "Nothing here!"
                taskList: Todo.list
                    .map(function(item, i) {
                        return { content: item.content, done: item.done, originalIndex: i }
                    })
                    .filter(function(item) { return !item.done })
            }
            TodoTaskList {
                listBottomPadding: root.fabSize + root.fabMargins * 2
                emptyPlaceholderIcon: "checklist"
                emptyPlaceholderText: "Finished tasks will go here"
                taskList: Todo.list
                    .map(function(item, i) {
                        return { content: item.content, done: item.done, originalIndex: i }
                    })
                    .filter(function(item) { return item.done })
            }
        }
    }

    // + FAB
    StyledRectangularShadow {
        target: fabButton
        radius: fabButton.buttonRadius
        blur: 0.6 * Tokens.elevationMargin
    }
    FloatingActionButton {
        id: fabButton
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: root.fabMargins
        anchors.bottomMargin: root.fabMargins
        baseSize: root.fabSize
        onClicked: root.showAddDialog = true
        iconText: "add"
    }

    function addTask() {
        if (todoInput.text.length === 0)
            return
        Todo.addTask(todoInput.text)
        root.showAddDialog = false
        tabBar.currentIndex = 0
        swipeView.currentIndex = 0
    }

    WindowDialog {
        anchors.fill: parent
        radius: Tokens.radiusSmall
        dialogMargin: Tokens.gapMedium
        show: root.showAddDialog
        title: "Add task"
        initialFocus: todoInput
        onVisibleChanged: if (!visible) todoInput.text = ""
        onDismiss: root.showAddDialog = false

        ToolbarTextField {
            id: todoInput
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Tokens.touchTarget
            leftPadding: Tokens.gapLarge
            colBackground: Theme.c.colSurfaceContainerHighest
            placeholderText: "Task description"
            onAccepted: root.addTask()
        }

        actions: [
            DialogButton {
                buttonText: "Cancel"
                onClicked: root.showAddDialog = false
            },
            DialogButton {
                variant: "filled"
                buttonText: "Add"
                enabled: todoInput.text.length > 0
                onClicked: root.addTask()
            }
        ]
    }
}
