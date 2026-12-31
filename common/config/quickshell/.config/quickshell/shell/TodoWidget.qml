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

    Item {
        anchors.fill: parent
        z: 9999
        visible: opacity > 0
        opacity: root.showAddDialog ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.OutCubic
            }
        }

        onVisibleChanged: {
            if (!visible) {
                todoInput.text = ""
                fabButton.focus = true
            }
        }

        // Scrim
        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusSmall
            color: Theme.c.colScrim
            MouseArea {
                hoverEnabled: true
                anchors.fill: parent
                preventStealing: true
                propagateComposedEvents: false
            }
        }

        // Add task dialog
        Rectangle {
            id: dialog
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.controlBottomGroupDialogPad
            implicitHeight: dialogColumnLayout.implicitHeight
            color: Theme.c.m3surfaceContainerHigh
            radius: Tokens.radiusNormal

            function addTask() {
                if (todoInput.text.length > 0) {
                    Todo.addTask(todoInput.text)
                    todoInput.text = ""
                    root.showAddDialog = false
                    tabBar.currentIndex = 0
                    swipeView.currentIndex = 0
                }
            }

            ColumnLayout {
                id: dialogColumnLayout
                anchors.fill: parent
                spacing: Tokens.gapLarge

                StyledText {
                    Layout.topMargin: Tokens.gapLarge
                    Layout.leftMargin: Tokens.gapLarge
                    Layout.rightMargin: Tokens.gapLarge
                    Layout.alignment: Qt.AlignLeft
                    color: Theme.c.m3onSurface
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                    text: "Add task"
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Tokens.gapLarge
                    Layout.rightMargin: Tokens.gapLarge
                    implicitHeight: todoInput.implicitHeight + Tokens.gapMedium * 2
                    radius: Tokens.radiusVerySmall
                    border.width: 2
                    border.color: todoInput.activeFocus
                        ? Theme.c.colPrimary : Theme.c.m3outline
                    color: "transparent"

                    TextInput {
                        id: todoInput
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.rightMargin: Tokens.gapMedium
                        color: activeFocus ? Theme.c.m3onSurface
                            : Theme.c.m3onSurfaceVariant
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                        selectionColor: Theme.c.colSecondaryContainer
                        selectedTextColor: Theme.c.m3onSecondaryContainer
                        focus: root.showAddDialog
                        onAccepted: dialog.addTask()
                        onTextChanged: placeholder.visible = text.length === 0

                        Text {
                            id: placeholder
                            text: "Task description"
                            color: Theme.c.m3outline
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                            anchors.verticalCenter: parent.verticalCenter
                            visible: todoInput.text.length === 0
                        }
                    }
                }

                RowLayout {
                    Layout.bottomMargin: Tokens.gapLarge
                    Layout.leftMargin: Tokens.gapLarge
                    Layout.rightMargin: Tokens.gapLarge
                    Layout.alignment: Qt.AlignRight
                    spacing: Tokens.gapSmall

                    DialogButton {
                        buttonText: "Cancel"
                        onClicked: root.showAddDialog = false
                    }
                    DialogButton {
                        buttonText: "Add"
                        enabled: todoInput.text.length > 0
                        onClicked: dialog.addTask()
                    }
                }
            }
        }
    }
}
