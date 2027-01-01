import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Picture setting (D-338): thumbnail, file name and a button. The page opens
// ImagePickerDialog on chooseClicked().
SettingsRow {
    id: root

    property string value: ""
    readonly property string path: value.replace(/^~(?=\/)/, String(Quickshell.env("HOME") || ""))

    signal chooseClicked()

    description: value === "" ? Translation.tr("No picture chosen")
        : thumbnail.status === Image.Error ? Translation.tr("This picture cannot be opened")
        : path.slice(path.lastIndexOf("/") + 1)

    Image {
        id: thumbnail
        visible: status === Image.Ready
        Layout.preferredWidth: 78
        Layout.preferredHeight: 44
        source: Tokens.fileUrl(root.path)
        sourceSize: Qt.size(312, 176)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Rectangle {
            id: mask
            anchors.fill: parent
            radius: Tokens.settingsGroupInnerRadius * 2
            visible: false
            layer.enabled: true
        }
    }
    SettingsButton {
        icon: "folder_open"
        tonal: root.value !== ""
        text: root.value === "" ? Translation.tr("Choose picture") : Translation.tr("Change")
        onClicked: root.chooseClicked()
    }
}
