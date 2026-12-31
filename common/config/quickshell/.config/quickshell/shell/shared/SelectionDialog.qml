import QtQuick
import QtQuick.Layouts
import Quickshell
import "Tokens.js" as Tokens

// Centred radio selection dialog — dots-hyprland SelectionDialog (D-219).
// Scrim + `dialogMargin` inset surfaceContainerHigh card with title, outline
// separators, StyledRadioButton list and Cancel/OK DialogButtons.
Item {
    id: root

    property real dialogPadding: 15
    property real dialogMargin: 30
    property string titleText: "Selection Dialog"
    property alias items: choiceModel.values
    property int selectedId: choiceListView.currentIndex
    property var defaultChoice

    signal canceled()
    signal selected(var result)

    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusSmall
        color: Theme.c.colScrim50
        MouseArea {
            hoverEnabled: true
            anchors.fill: parent
            preventStealing: true
            propagateComposedEvents: false
        }
    }

    Rectangle {
        id: dialog
        color: Theme.c.m3surfaceContainerHigh
        radius: Tokens.radiusNormal
        anchors.fill: parent
        anchors.margins: root.dialogMargin
        implicitHeight: dialogColumnLayout.implicitHeight

        ColumnLayout {
            id: dialogColumnLayout
            anchors.fill: parent
            spacing: 16

            StyledText {
                Layout.topMargin: root.dialogPadding
                Layout.leftMargin: root.dialogPadding
                Layout.rightMargin: root.dialogPadding
                Layout.alignment: Qt.AlignLeft
                color: Theme.c.m3onSurface
                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                text: root.titleText
            }

            Rectangle {
                color: Theme.c.m3outline
                implicitHeight: 1
                Layout.fillWidth: true
                Layout.leftMargin: root.dialogPadding
                Layout.rightMargin: root.dialogPadding
            }

            StyledListView {
                id: choiceListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                currentIndex: root.defaultChoice !== undefined
                    ? root.items.indexOf(root.defaultChoice) : -1
                spacing: 6

                model: ScriptModel {
                    id: choiceModel
                }

                delegate: StyledRadioButton {
                    id: radioButton
                    required property var modelData
                    required property int index
                    anchors {
                        left: parent ? parent.left : undefined
                        right: parent ? parent.right : undefined
                        leftMargin: root.dialogPadding
                        rightMargin: root.dialogPadding
                    }

                    description: String(modelData)
                    checked: index === choiceListView.currentIndex
                    onCheckedChanged: {
                        if (checked)
                            choiceListView.currentIndex = index
                    }
                }
            }

            Rectangle {
                color: Theme.c.m3outline
                implicitHeight: 1
                Layout.fillWidth: true
                Layout.leftMargin: root.dialogPadding
                Layout.rightMargin: root.dialogPadding
            }

            RowLayout {
                Layout.bottomMargin: root.dialogPadding
                Layout.leftMargin: root.dialogPadding
                Layout.rightMargin: root.dialogPadding
                Layout.alignment: Qt.AlignRight

                DialogButton {
                    buttonText: "Cancel"
                    onClicked: root.canceled()
                }
                DialogButton {
                    buttonText: "OK"
                    onClicked: root.selected(
                        root.selectedId === -1 ? null
                        : root.items[root.selectedId])
                }
            }
        }
    }
}
