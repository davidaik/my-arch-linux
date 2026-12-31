import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Directory breadcrumb bar — dots-hyprland AddressBreadcrumb (D-219).
ListView {
    id: root

    required property var directory
    property var breadcrumbDirectory: ""
    signal navigateToDirectory(string path)

    Component.onCompleted: breadcrumbDirectory = directory
    onDirectoryChanged: {
        if (String(breadcrumbDirectory).startsWith(String(directory)))
            return
        breadcrumbDirectory = directory
    }

    orientation: ListView.Horizontal
    clip: true
    spacing: 2

    model: String(breadcrumbDirectory).split("/")
    delegate: SelectionGroupButton {
        id: folderButton
        required property var modelData
        required property int index
        buttonText: index === 0 ? "/" : modelData
        toggled: {
            if (String(root.directory).trim() === "/")
                return index === 0
            return index === String(root.directory).split("/").length - 1
        }
        leftmost: index === 0
        rightmost: index === String(root.breadcrumbDirectory).split("/").length - 1

        onClicked: {
            root.navigateToDirectory(
                String(root.breadcrumbDirectory).split("/")
                    .slice(0, index + 1).join("/"))
        }
    }
}
