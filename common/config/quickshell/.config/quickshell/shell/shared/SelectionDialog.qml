import QtQuick
import QtQuick.Layouts
import Quickshell
import "Tokens.js" as Tokens

// Radio selection dialog (D-219) in the shared dialog frame (D-335). Meant for
// a Loader: it opens when it is created.
WindowDialog {
    id: root

    property string titleText: "Selection Dialog"
    property alias items: choiceModel.values
    property alias selectedId: choiceListView.currentIndex
    property var defaultChoice

    signal canceled()
    signal selected(var result)

    title: titleText
    dialogHeight: 640
    dialogMargin: Tokens.gapLarge
    radius: Tokens.radiusSmall
    onDismiss: canceled()
    Component.onCompleted: {
        choiceListView.positionViewAtIndex(choiceListView.currentIndex, ListView.Center)
        show = true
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
            required property var modelData
            required property int index
            anchors {
                left: parent ? parent.left : undefined
                right: parent ? parent.right : undefined
            }

            description: String(modelData)
            checked: index === choiceListView.currentIndex
            onCheckedChanged: {
                if (checked)
                    choiceListView.currentIndex = index
            }
        }
    }

    actions: [
        DialogButton {
            buttonText: "Cancel"
            onClicked: root.canceled()
        },
        DialogButton {
            variant: "filled"
            buttonText: "Select"
            enabled: root.selectedId >= 0
            onClicked: root.selected(root.items[root.selectedId])
        }
    ]
}
