import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Text setting (D-316): a full-width field below the label, or a small one at
// the end of the row (`compact`, for one or two characters).
SettingsRow {
    id: root

    property string value: ""
    property string placeholder: ""
    property bool multiline: false
    property bool compact: false
    property string actionText: ""
    property string actionIcon: ""

    signal edited(string value)
    signal accepted()
    signal actionClicked()

    stacked: !compact

    Loader {
        active: root.compact
        visible: active
        sourceComponent: SettingsField {
            implicitWidth: 76
            horizontalAlignment: TextEdit.AlignHCenter
            value: root.value
            onEdited: (value) => root.edited(value)
            onAccepted: root.accepted()
        }
    }

    below: RowLayout {
        visible: !root.compact
        Layout.fillWidth: true
        spacing: 8

        Loader {
            active: !root.compact
            Layout.fillWidth: true
            sourceComponent: SettingsField {
                value: root.value
                placeholderText: root.placeholder
                multiline: root.multiline
                onEdited: (value) => root.edited(value)
                onAccepted: root.accepted()
            }
        }
        SettingsButton {
            visible: root.actionText !== ""
            text: root.actionText
            icon: root.actionIcon
            onClicked: root.actionClicked()
        }
    }
}
