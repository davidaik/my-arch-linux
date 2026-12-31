import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// To-do list view — dots-hyprland `TaskList` (D-227). Renders unfinished or
// done tasks from `Todo.list` (passed pre-filtered with their original indices
// in `taskList`), with a check/remove_done toggle, a delete button and an
// empty placeholder.
Item {
    id: root

    required property var taskList
    property string emptyPlaceholderIcon: "check_circle"
    property string emptyPlaceholderText: "Nothing here!"
    property int listBottomPadding: 80

    StyledListView {
        id: listView
        anchors.fill: parent
        anchors.bottomMargin: root.listBottomPadding
        spacing: Tokens.gapSmall
        animateAppearance: false
        clip: true
        model: ScriptModel {
            values: root.taskList
        }
        delegate: Item {
            id: todoItem
            required property var modelData
            implicitHeight: todoItemRectangle.implicitHeight
            width: ListView.view.width
            clip: true

            Rectangle {
                id: todoItemRectangle
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                implicitHeight: todoContentRowLayout.implicitHeight
                color: Theme.c.colLayer2
                radius: Tokens.radiusSmall

                ColumnLayout {
                    id: todoContentRowLayout
                    anchors.left: parent.left
                    anchors.right: parent.right

                    StyledText {
                        Layout.fillWidth: true
                        Layout.leftMargin: Tokens.gapMedium
                        Layout.rightMargin: Tokens.gapMedium
                        Layout.topMargin: Tokens.gapSmall
                        text: todoItem.modelData.content
                        wrapMode: Text.Wrap
                        color: Theme.c.colOnLayer1
                        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    }
                    RowLayout {
                        Layout.leftMargin: Tokens.gapMedium
                        Layout.rightMargin: Tokens.gapMedium
                        Layout.bottomMargin: Tokens.gapSmall
                        Item {
                            Layout.fillWidth: true
                        }
                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: Tokens.radiusSmall
                            colBackground: "transparent"
                            colBackgroundHover: Theme.c.colLayer2Hover
                            colRipple: Theme.c.colLayer2Active
                            onClicked: {
                                if (!todoItem.modelData.done)
                                    Todo.markDone(todoItem.modelData.originalIndex)
                                else
                                    Todo.markUnfinished(todoItem.modelData.originalIndex)
                            }
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                text: todoItem.modelData.done ? "remove_done" : "check"
                                iconSize: Tokens.fontSizeLarger
                                color: Theme.c.colOnLayer1
                            }
                        }
                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: Tokens.radiusSmall
                            colBackground: "transparent"
                            colBackgroundHover: Theme.c.colLayer2Hover
                            colRipple: Theme.c.colLayer2Active
                            onClicked: Todo.deleteItem(todoItem.modelData.originalIndex)
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                text: "delete_forever"
                                iconSize: Tokens.fontSizeLarger
                                color: Theme.c.colOnLayer1
                            }
                        }
                    }
                }
            }
        }
    }

    // Empty placeholder (dots TaskList)
    Item {
        anchors.fill: parent
        anchors.bottomMargin: root.listBottomPadding
        visible: root.taskList.length === 0

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                iconSize: 55
                color: Theme.c.colOutline
                text: root.emptyPlaceholderIcon
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                color: Theme.c.colOutline
                horizontalAlignment: Text.AlignHCenter
                text: root.emptyPlaceholderText
            }
        }
    }
}
