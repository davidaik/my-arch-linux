import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Directory address bar — dots-hyprland AddressBar (D-219). Parent-directory
// button, breadcrumb or editable path field, and an edit toggle.
Rectangle {
    id: root

    required property var directory
    property bool showBreadcrumb: true
    property real padding: 6

    signal navigateToDirectory(string path)

    function parentDirectory(path) {
        var p = String(path || "/")
        if (p === "/")
            return "/"
        p = p.replace(/\/+$/, "")
        var idx = p.lastIndexOf("/")
        return idx <= 0 ? "/" : p.substring(0, idx)
    }

    implicitWidth: mainLayout.implicitWidth + padding * 2
    implicitHeight: mainLayout.implicitHeight + padding * 2
    color: Theme.c.colLayer2

    function focusBreadcrumb() {
        root.showBreadcrumb = false
        addressInput.forceActiveFocus()
    }

    onShowBreadcrumbChanged: addressInput.text = String(root.directory || "")

    RowLayout {
        id: mainLayout
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: 8

        RippleButton {
            downAction: () => root.navigateToDirectory(
                root.parentDirectory(root.directory))
            contentItem: MaterialSymbol {
                text: "drive_folder_upload"
                iconSize: Tokens.fontSizeLarger
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                id: directoryEntry
                visible: !root.showBreadcrumb
                anchors.fill: parent
                color: Theme.c.colLayer1
                radius: Tokens.radiusFull

                Keys.onPressed: (event) => {
                    if (directoryEntry.visible && event.key === Qt.Key_Escape) {
                        root.showBreadcrumb = true
                        event.accepted = true
                        return
                    }
                    event.accepted = false
                }

                StyledTextInput {
                    id: addressInput
                    anchors.fill: parent
                    leftPadding: 10
                    rightPadding: 10
                    text: String(root.directory || "")

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Return
                            || event.key === Qt.Key_Enter) {
                            root.navigateToDirectory(text)
                            root.showBreadcrumb = true
                            event.accepted = true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        hoverEnabled: true
                        cursorShape: Qt.IBeamCursor
                    }
                }
            }

            Loader {
                id: breadcrumbLoader
                active: root.showBreadcrumb
                visible: root.showBreadcrumb
                anchors.fill: parent
                sourceComponent: AddressBreadcrumb {
                    directory: root.directory
                    onNavigateToDirectory: (dir) => root.navigateToDirectory(dir)
                }
            }
        }

        RippleButton {
            id: dirEditButton
            toggled: !root.showBreadcrumb
            downAction: () => root.showBreadcrumb = !root.showBreadcrumb
            contentItem: MaterialSymbol {
                text: "edit"
                iconSize: Tokens.fontSizeLarger
                color: dirEditButton.toggled ? Theme.c.colOnPrimary
                    : Theme.c.colOnLayer2
            }
        }
    }
}
