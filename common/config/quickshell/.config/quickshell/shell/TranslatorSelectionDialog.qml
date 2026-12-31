import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland SelectionDialog (D-214): full-panel translucent scrim
// (Theme.c.colScrim50, dots transparentize(m3scrim, 0.5)) with a 30 px inset
// colSurfaceContainerHigh card (radius normal), 19 px title, divider, radio
// list, divider and right-aligned Cancel/OK DialogButtons. Rows are inset 15 px
// via anchors (dots delegate anchors left/right) so their content never touches
// the card edges.
Item {
    id: dialogRoot

    property real dialogPadding: 15
    property real dialogMargin: 30
    property string titleText: "Selection Dialog"
    property var items: []
    property int selectedId: choiceListView.currentIndex
    property var defaultChoice

    signal canceled()
    signal selected(var result)

    Rectangle { // Scrim
        id: scrimOverlay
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

    Rectangle { // The dialog
        id: dialog
        color: Theme.c.colSurfaceContainerHigh
        radius: Tokens.radiusNormal
        anchors.fill: parent
        anchors.margins: dialogRoot.dialogMargin

        ColumnLayout {
            id: dialogColumnLayout
            anchors.fill: parent
            spacing: 16

            Text {
                id: dialogTitle
                Layout.topMargin: dialogRoot.dialogPadding
                Layout.leftMargin: dialogRoot.dialogPadding
                Layout.rightMargin: dialogRoot.dialogPadding
                Layout.alignment: Qt.AlignLeft
                color: Theme.c.colOnSurface
                font.family: Tokens.fontTitle
                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                font.weight: Tokens.weightTitle
                text: dialogRoot.titleText
                textFormat: Text.PlainText
            }

            Rectangle {
                color: Theme.c.colOutline
                implicitHeight: 1
                Layout.fillWidth: true
                Layout.leftMargin: dialogRoot.dialogPadding
                Layout.rightMargin: dialogRoot.dialogPadding
            }

            ListView {
                id: choiceListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                currentIndex: dialogRoot.defaultChoice !== undefined
                    ? dialogRoot.items.indexOf(dialogRoot.defaultChoice) : -1
                spacing: 6
                model: dialogRoot.items
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: choiceRow
                    required property var modelData
                    required property int index
                    anchors {
                        left: parent ? parent.left : undefined
                        right: parent ? parent.right : undefined
                        leftMargin: dialogRoot.dialogPadding
                        rightMargin: dialogRoot.dialogPadding
                    }
                    // dots StyledRadioButton: 20 px content + 4 px padding
                    height: 28
                    color: "transparent"

                    RowLayout {
                        anchors.fill: parent
                        spacing: 12

                        Rectangle { // Radio indicator
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            Layout.alignment: Qt.AlignVCenter
                            radius: Tokens.radiusFull
                            border.width: 2
                            border.color: choiceRow.index
                                    === choiceListView.currentIndex
                                ? Theme.c.colPrimary
                                : Theme.c.colOnSurfaceVariant
                            color: "transparent"

                            Rectangle {
                                anchors.centerIn: parent
                                width: choiceRow.index
                                        === choiceListView.currentIndex
                                    ? 10 : 4
                                height: width
                                radius: Tokens.radiusFull
                                color: Theme.c.colPrimary
                                opacity: choiceRow.index
                                        === choiceListView.currentIndex
                                    ? 1 : 0
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: String(choiceRow.modelData)
                            color: Theme.c.colOnSurface
                            elide: Text.ElideRight
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            choiceListView.currentIndex = choiceRow.index
                        }
                    }
                }

            }

            Rectangle {
                color: Theme.c.colOutline
                implicitHeight: 1
                Layout.fillWidth: true
                Layout.leftMargin: dialogRoot.dialogPadding
                Layout.rightMargin: dialogRoot.dialogPadding
            }

            RowLayout {
                id: dialogButtonsRowLayout
                Layout.bottomMargin: dialogRoot.dialogPadding
                Layout.leftMargin: dialogRoot.dialogPadding
                Layout.rightMargin: dialogRoot.dialogPadding
                Layout.alignment: Qt.AlignRight
                spacing: 5

                TranslatorDialogButton {
                    buttonText: "Cancel"
                    onClicked: dialogRoot.canceled()
                }
                TranslatorDialogButton {
                    buttonText: "OK"
                    onClicked: dialogRoot.selected(
                        dialogRoot.selectedId === -1 ? null
                        : dialogRoot.items[dialogRoot.selectedId]
                    )
                }
            }
        }
    }
}
